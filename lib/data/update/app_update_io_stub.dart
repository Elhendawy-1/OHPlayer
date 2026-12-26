class AppUpdateCancelledException implements Exception {
  const AppUpdateCancelledException();
}

abstract class AppUpdateTransport {
  Future<String?> fetchText(String url);

  Future<String> downloadApk({
    required String url,
    required String fileName,
    required void Function(int received, int total) onProgress,
    required bool Function() isCancelled,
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
  }) {
    throw UnsupportedError('APK downloads are supported on Android only.');
  }
}
