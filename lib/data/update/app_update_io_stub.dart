class AppUpdateCancelledException implements Exception {
  const AppUpdateCancelledException();
}

class AppUpdatePausedException implements Exception {
  const AppUpdatePausedException({
    required this.downloadedBytes,
    required this.totalBytes,
  });

  final int downloadedBytes;
  final int totalBytes;
}

class AppUpdateInsufficientStorageException implements Exception {
  const AppUpdateInsufficientStorageException({
    this.requiredBytes = 0,
    this.availableBytes = 0,
  });

  final int requiredBytes;
  final int availableBytes;
}

abstract class AppUpdateTransport {
  Future<String?> fetchText(String url);

  Future<String> downloadApk({
    required String url,
    required String fileName,
    required void Function(int received, int total) onProgress,
    required bool Function() isCancelled,
    bool Function()? isPaused,
    int resumeFromBytes = 0,
  });
}

AppUpdateTransport createPlatformUpdateTransport() => _StubUpdateTransport();

Future<bool> verifyDownloadedApkFileSha256(
  String filePath,
  String? expectedSha256,
) async =>
    true;

class _StubUpdateTransport implements AppUpdateTransport {
  @override
  Future<String?> fetchText(String url) async => null;

  @override
  Future<String> downloadApk({
    required String url,
    required String fileName,
    required void Function(int received, int total) onProgress,
    required bool Function() isCancelled,
    bool Function()? isPaused,
    int resumeFromBytes = 0,
  }) {
    throw UnsupportedError('APK downloads are supported on Android only.');
  }
}
