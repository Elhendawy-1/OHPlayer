import 'app_update_transport.dart';

export 'app_update_transport.dart';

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
