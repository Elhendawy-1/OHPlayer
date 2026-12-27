import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/security/app_update_security.dart';

void main() {
  group('AppUpdateSecurity Allowlists & SHA-256', () {
    test('permits verified GitHub release & CDN HTTPS APK URLs', () {
      for (final url in const [
        'https://github.com/Elhendawy-1/OHPlayer/releases/download/v4.2.0/OH-Player-Universal.apk',
        'https://raw.githubusercontent.com/Elhendawy-1/OHPlayer/main/OH-Player.apk',
        'https://objects.githubusercontent.com/github-production-release-asset-2e65be/12345/OH-Player.apk?sig=abc',
        'https://release-assets.githubusercontent.com/github-production-release-asset/12345/OH-Player.apk',
        'https://github-releases.githubusercontent.com/12345/OH-Player.apk',
      ]) {
        expect(AppUpdateSecurity.isAllowedApkDownloadUrl(url), isTrue, reason: url);
        expect(AppUpdateSecurity.isAllowedBrowserUpdateUrl(url), isTrue, reason: url);
      }
    });

    test('permits official OH Player GitHub release pages for browser fallback', () {
      for (final url in const [
        'https://github.com/Elhendawy-1/OHPlayer/releases',
        'https://github.com/Elhendawy-1/OHPlayer/releases/latest',
        'https://github.com/Elhendawy-1/OHPlayer/releases/tag/v4.2.0',
      ]) {
        expect(AppUpdateSecurity.isAllowedBrowserUpdateUrl(url), isTrue, reason: url);
        expect(AppUpdateSecurity.isAllowedApkDownloadUrl(url), isFalse, reason: url);
      }
    });

    test('blocks cleartext HTTP, lookalike hosts, other repos, userinfo, and control chars', () {
      for (final bad in const [
        '',
        'http://github.com/Elhendawy-1/OHPlayer/releases/download/v4.2.0/OH-Player.apk',
        'http://objects.githubusercontent.com/asset.apk',
        'https://github.com.evil.com/Elhendawy-1/OHPlayer/releases/download/v4.2.0/OH-Player.apk',
        'https://evil.com/Elhendawy-1/OHPlayer/releases/latest',
        'https://github.com/OtherUser/OHPlayer/releases/download/v4.2.0/OH-Player.apk',
        'https://github.com/OtherUser/OHPlayer/releases/latest',
        'https://user:pass@github.com/Elhendawy-1/OHPlayer/releases/download/v4.2.0/OH-Player.apk',
        'https://github.com/Elhendawy-1/OHPlayer/releases/download/v4.2.0/not-an-apk.zip',
        'javascript:alert(1)',
        'file:///sdcard/Download/OH-Player.apk',
        'https://github.com/Elhendawy-1/OHPlayer/releases/latest\nhttps://evil.com',
      ]) {
        expect(AppUpdateSecurity.isAllowedApkDownloadUrl(bad), isFalse, reason: bad);
        expect(AppUpdateSecurity.isAllowedBrowserUpdateUrl(bad), isFalse, reason: bad);
      }
    });

    test('verifies streamed SHA-256 in constant time and fails closed on mismatch', () async {
      final data = List<int>.generate(4096, (i) => i % 251);
      final digest = await AppUpdateSecurity.computeSha256Hex(data);

      expect(AppUpdateSecurity.isValidSha256Hex(digest), isTrue);
      expect(
        await AppUpdateSecurity.verifyStreamSha256(
          byteStream: Stream.fromIterable([data.sublist(0, 1024), data.sublist(1024)]),
          expectedSha256Hex: digest.toUpperCase(),
          allowMissingExpected: false,
        ),
        isTrue,
      );
      expect(
        await AppUpdateSecurity.verifyStreamSha256(
          byteStream: Stream.value(data),
          expectedSha256Hex: 'a' * 64,
          allowMissingExpected: false,
        ),
        isFalse,
      );
      expect(
        await AppUpdateSecurity.verifyStreamSha256(
          byteStream: Stream.value(data),
          expectedSha256Hex: 'not-valid-hex',
          allowMissingExpected: true,
        ),
        isFalse,
      );
    });

    test('Android Kotlin UpdateDownloadService and MainActivity enforce strict HTTPS allowlists', () {
      final serviceKt = File(
        'android/app/src/main/kotlin/com/ohplayer/app/UpdateDownloadService.kt',
      ).readAsStringSync();
      expect(serviceKt, contains('isAllowedUpdateUrl'));
      expect(serviceKt, contains('isAllowedBrowserUpdateUrl'));
      expect(serviceKt, contains('objects.githubusercontent.com'));
      expect(serviceKt, contains('release-assets.githubusercontent.com'));
      expect(serviceKt, contains('github-releases.githubusercontent.com'));
      expect(serviceKt, contains('instanceFollowRedirects = false'));
      expect(serviceKt, contains('Accept-Encoding'));
      expect(serviceKt, contains('FileChannel'));
      expect(serviceKt, contains('.chunks.json'));
      expect(serviceKt, contains('updateDownloadComplete'));

      final mainActivityKt = File(
        'android/app/src/main/kotlin/com/ohplayer/app/MainActivity.kt',
      ).readAsStringSync();
      expect(mainActivityKt, contains('"openExternalUrl"'));
      expect(mainActivityKt, contains('openValidatedExternalUrl'));
      expect(mainActivityKt, contains('UpdateDownloadService.isAllowedBrowserUpdateUrl'));
    });
  });
}
