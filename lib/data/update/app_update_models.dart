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
      downloadedApkPath: clearDownloadedApkPath
          ? null
          : (downloadedApkPath ?? this.downloadedApkPath),
      selectedVariant: selectedVariant ?? this.selectedVariant,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      dismissedVersion: dismissedVersion ?? this.dismissedVersion,
    );
  }
}
