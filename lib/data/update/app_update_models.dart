import '../../core/security/app_update_security.dart';

enum UpdatePriority { routine, urgent }

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.version,
    required this.priority,
    required this.titleEn,
    required this.titleAr,
    required this.notesEn,
    required this.notesAr,
    this.arm64Url,
    this.universalUrl,
    this.arm64Sha256,
    this.universalSha256,
    this.sha256,
    this.releasePageUrl,
    this.publishedAt,
  });

  final String version;
  final UpdatePriority priority;
  final String titleEn;
  final String titleAr;
  final String notesEn;
  final String notesAr;
  final String? arm64Url;
  final String? universalUrl;
  final String? arm64Sha256;
  final String? universalSha256;
  final String? sha256;
  final String? releasePageUrl;
  final String? publishedAt;

  bool get isUrgent => priority == UpdatePriority.urgent;

  bool get hasDownloadableApk =>
      (arm64Url != null && arm64Url!.isNotEmpty) ||
      (universalUrl != null && universalUrl!.isNotEmpty);

  String pickVariantLabel(List<String> supportedAbis) {
    final hasArm64 = supportedAbis.any(
      (a) => a.toLowerCase().contains('arm64'),
    );
    if (hasArm64 && arm64Url != null && arm64Url!.isNotEmpty) {
      return 'ARM64';
    }
    if (universalUrl != null && universalUrl!.isNotEmpty) {
      return 'Universal';
    }
    return 'ARM64';
  }

  String? pickApkUrl(List<String> supportedAbis) {
    final hasArm64 = supportedAbis.any(
      (a) => a.toLowerCase().contains('arm64'),
    );
    if (hasArm64 && arm64Url != null && arm64Url!.isNotEmpty) {
      return arm64Url;
    }
    if (universalUrl != null && universalUrl!.isNotEmpty) {
      return universalUrl;
    }
    return arm64Url;
  }

  /// Returns the verified HTTPS URL to open in the system browser for manual
  /// download. Prefers the direct APK release asset URL, falling back to the
  /// release page or latest release URL.
  String pickBrowserDownloadUrl(List<String> supportedAbis) {
    final apkUrl = pickApkUrl(supportedAbis)?.trim();
    if (apkUrl != null &&
        apkUrl.isNotEmpty &&
        AppUpdateSecurity.isAllowedBrowserUpdateUrl(apkUrl)) {
      return apkUrl;
    }
    final releaseUrl = releasePageUrl?.trim();
    if (releaseUrl != null &&
        releaseUrl.isNotEmpty &&
        AppUpdateSecurity.isAllowedBrowserUpdateUrl(releaseUrl)) {
      return releaseUrl;
    }
    return AppUpdateSecurity.latestReleasePageUrl;
  }

  /// Returns the optional expected SHA-256 hex digest for the APK variant
  /// chosen by [pickApkUrl], or `null` if the manifest did not include one.
  String? pickApkSha256(List<String> supportedAbis) {
    final hasArm64 = supportedAbis.any(
      (a) => a.toLowerCase().contains('arm64'),
    );
    if (hasArm64 && arm64Url != null && arm64Url!.isNotEmpty) {
      final v = arm64Sha256?.trim();
      if (v != null && v.isNotEmpty) return v;
    } else if (universalUrl != null && universalUrl!.isNotEmpty) {
      final v = universalSha256?.trim();
      if (v != null && v.isNotEmpty) return v;
    }
    final fallback = sha256?.trim();
    return (fallback != null && fallback.isNotEmpty) ? fallback : null;
  }

  static String _normalizeVersion(String raw) {
    var v = raw.trim();
    if (v.startsWith('v') || v.startsWith('V')) {
      v = v.substring(1);
    }
    return v;
  }

  static AppUpdateInfo? tryParseManifestJson(Map<String, dynamic> json) {
    final rawVer = json['version']?.toString().trim() ?? '';
    if (rawVer.isEmpty) return null;
    final version = _normalizeVersion(rawVer);

    final rawArm64 = json['arm64Url']?.toString().trim() ?? '';
    final rawUniversal = json['universalUrl']?.toString().trim() ?? '';
    final arm64 = rawArm64.isNotEmpty &&
            AppUpdateSecurity.isAllowedApkDownloadUrl(rawArm64)
        ? rawArm64
        : null;
    final universal = rawUniversal.isNotEmpty &&
            AppUpdateSecurity.isAllowedApkDownloadUrl(rawUniversal)
        ? rawUniversal
        : null;
    if (arm64 == null && universal == null) return null;

    final rawPriority = json['priority']?.toString().trim().toLowerCase() ?? '';
    final priority = (rawPriority == 'urgent' ||
            rawPriority == 'critical' ||
            rawPriority == 'important')
        ? UpdatePriority.urgent
        : UpdatePriority.routine;

    return AppUpdateInfo(
      version: version,
      priority: priority,
      titleEn: json['titleEn']?.toString().trim().isNotEmpty == true
          ? json['titleEn'].toString().trim()
          : 'OH Player v$version',
      titleAr: json['titleAr']?.toString().trim().isNotEmpty == true
          ? json['titleAr'].toString().trim()
          : 'تحديث OH Player v$version',
      notesEn: json['notesEn']?.toString().trim() ?? '',
      notesAr: json['notesAr']?.toString().trim() ?? '',
      arm64Url: arm64,
      universalUrl: universal,
      arm64Sha256: json['arm64Sha256']?.toString().trim(),
      universalSha256: json['universalSha256']?.toString().trim(),
      sha256: json['sha256']?.toString().trim(),
      releasePageUrl: json['releasePageUrl']?.toString().trim(),
      publishedAt: json['publishedAt']?.toString().trim(),
    );
  }

  static AppUpdateInfo? tryParseGitHubReleaseJson(Map<String, dynamic> json) {
    final rawTag = json['tag_name']?.toString().trim() ?? '';
    if (rawTag.isEmpty) return null;
    final version = _normalizeVersion(rawTag);

    final title = json['name']?.toString().trim() ?? '';
    final body = json['body']?.toString().trim() ?? '';
    final isUrgent = AppUpdateSecurity.detectUrgentFromReleaseText(title, body);

    String? arm64;
    String? universal;
    final assets = json['assets'];
    if (assets is List) {
      for (final asset in assets) {
        if (asset is! Map) continue;
        final name = asset['name']?.toString().trim().toLowerCase() ?? '';
        final url = asset['browser_download_url']?.toString().trim() ?? '';
        if (url.isEmpty || !AppUpdateSecurity.isAllowedApkDownloadUrl(url)) {
          continue;
        }
        if (name.contains('universal')) {
          universal ??= url;
        } else if (name.endsWith('.apk')) {
          arm64 ??= url;
        }
      }
    }
    if (arm64 == null && universal == null) return null;

    return AppUpdateInfo(
      version: version,
      priority: isUrgent ? UpdatePriority.urgent : UpdatePriority.routine,
      titleEn: title.isNotEmpty ? title : 'OH Player v$version',
      titleAr: title.isNotEmpty ? title : 'تحديث OH Player v$version',
      notesEn: body,
      notesAr: body,
      arm64Url: arm64,
      universalUrl: universal,
      releasePageUrl: json['html_url']?.toString().trim(),
      publishedAt: json['published_at']?.toString().trim(),
    );
  }
}

enum AppUpdatePhase {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  paused,
  readyToInstall,
  needsInstallPermission,
  error,
}

class AppUpdateState {
  const AppUpdateState({
    this.phase = AppUpdatePhase.idle,
    this.availableUpdate,
    this.downloadProgress = 0.0,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.speedBytesPerSec = 0.0,
    this.etaMs = 0,
    this.isPaused = false,
    this.insufficientStorage = false,
    this.downloadedApkPath,
    this.selectedVariant = 'ARM64',
    this.errorMessage,
    this.dismissedVersion,
  });

  final AppUpdatePhase phase;
  final AppUpdateInfo? availableUpdate;
  final double downloadProgress;
  final int downloadedBytes;
  final int totalBytes;
  final double speedBytesPerSec;
  final int etaMs;
  final bool isPaused;
  final bool insufficientStorage;
  final String? downloadedApkPath;
  final String selectedVariant;
  final String? errorMessage;
  final String? dismissedVersion;

  bool get shouldShowBanner =>
      availableUpdate != null && dismissedVersion != availableUpdate!.version;

  AppUpdateState copyWith({
    AppUpdatePhase? phase,
    AppUpdateInfo? availableUpdate,
    bool clearAvailableUpdate = false,
    double? downloadProgress,
    int? downloadedBytes,
    int? totalBytes,
    double? speedBytesPerSec,
    int? etaMs,
    bool? isPaused,
    bool? insufficientStorage,
    String? downloadedApkPath,
    bool clearDownloadedApkPath = false,
    String? selectedVariant,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? dismissedVersion,
  }) {
    return AppUpdateState(
      phase: phase ?? this.phase,
      availableUpdate: clearAvailableUpdate
          ? null
          : (availableUpdate ?? this.availableUpdate),
      downloadProgress: downloadProgress ?? this.downloadProgress,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      etaMs: etaMs ?? this.etaMs,
      isPaused: isPaused ?? this.isPaused,
      insufficientStorage: insufficientStorage ?? this.insufficientStorage,
      downloadedApkPath: clearDownloadedApkPath
          ? null
          : (downloadedApkPath ?? this.downloadedApkPath),
      selectedVariant: selectedVariant ?? this.selectedVariant,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      dismissedVersion: dismissedVersion ?? this.dismissedVersion,
    );
  }

  Map<String, dynamic> toPersistJson() {
    return {
      'phase': phase.name,
      'version': availableUpdate?.version,
      'selectedVariant': selectedVariant,
      'downloadProgress': downloadProgress,
      'downloadedBytes': downloadedBytes,
      'totalBytes': totalBytes,
      'isPaused': isPaused,
      'insufficientStorage': insufficientStorage,
      'downloadedApkPath': downloadedApkPath,
      'errorMessage': errorMessage,
      'arm64Url': availableUpdate?.arm64Url,
      'universalUrl': availableUpdate?.universalUrl,
      'arm64Sha256': availableUpdate?.arm64Sha256,
      'universalSha256': availableUpdate?.universalSha256,
      'sha256': availableUpdate?.sha256,
      'releasePageUrl': availableUpdate?.releasePageUrl,
      'titleEn': availableUpdate?.titleEn,
      'titleAr': availableUpdate?.titleAr,
      'notesEn': availableUpdate?.notesEn,
      'notesAr': availableUpdate?.notesAr,
      'priority': availableUpdate?.priority.name,
    };
  }

  static AppUpdateState? fromPersistJson(Map<String, dynamic> json) {
    final phaseName = json['phase']?.toString();
    final phase = AppUpdatePhase.values.firstWhere(
      (p) => p.name == phaseName,
      orElse: () => AppUpdatePhase.idle,
    );
    if (phase == AppUpdatePhase.idle || phase == AppUpdatePhase.upToDate) {
      return null;
    }
    AppUpdateInfo? info;
    final version = json['version']?.toString().trim() ?? '';
    final arm64Url = json['arm64Url']?.toString().trim();
    var universalUrl = json['universalUrl']?.toString().trim();
    final nativeUrl = json['url']?.toString().trim();
    if ((arm64Url == null || arm64Url.isEmpty) &&
        (universalUrl == null || universalUrl.isEmpty) &&
        nativeUrl != null &&
        nativeUrl.isNotEmpty &&
        AppUpdateSecurity.isAllowedApkDownloadUrl(nativeUrl)) {
      universalUrl = nativeUrl;
    }
    if (version.isNotEmpty &&
        ((arm64Url != null && arm64Url.isNotEmpty) ||
            (universalUrl != null && universalUrl.isNotEmpty))) {
      info = AppUpdateInfo(
        version: version,
        priority: json['priority']?.toString() == UpdatePriority.urgent.name
            ? UpdatePriority.urgent
            : UpdatePriority.routine,
        titleEn: json['titleEn']?.toString() ?? 'OH Player v$version',
        titleAr: json['titleAr']?.toString() ?? 'تحديث OH Player v$version',
        notesEn: json['notesEn']?.toString() ?? '',
        notesAr: json['notesAr']?.toString() ?? '',
        arm64Url: arm64Url,
        universalUrl: universalUrl,
        arm64Sha256: json['arm64Sha256']?.toString(),
        universalSha256: json['universalSha256']?.toString(),
        sha256: json['sha256']?.toString(),
        releasePageUrl: json['releasePageUrl']?.toString(),
      );
    }
    return AppUpdateState(
      phase: phase,
      availableUpdate: info,
      selectedVariant: json['selectedVariant']?.toString() ?? 'ARM64',
      downloadProgress: (json['downloadProgress'] as num?)?.toDouble() ?? 0.0,
      downloadedBytes: (json['downloadedBytes'] as num?)?.toInt() ?? 0,
      totalBytes: (json['totalBytes'] as num?)?.toInt() ?? 0,
      isPaused: json['isPaused'] == true || phase == AppUpdatePhase.paused,
      insufficientStorage: json['insufficientStorage'] == true,
      downloadedApkPath: json['downloadedApkPath']?.toString(),
      errorMessage: json['errorMessage']?.toString(),
    );
  }
}
