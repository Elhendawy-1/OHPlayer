import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/security/subtitle_path_guard.dart';
import 'package:path/path.dart' as p;

void main() {
  group('SubtitlePathGuard', () {
    late Directory tempRoot;

    setUp(() {
      tempRoot = Directory.systemTemp.createTempSync('oh_sub_guard_');
    });

    tearDown(() {
      if (tempRoot.existsSync()) {
        tempRoot.deleteSync(recursive: true);
      }
    });

    test('allows file inside root and blocks traversal or null byte', () {
      final safe = p.join(tempRoot.path, 'movie.srt');
      File(safe).writeAsStringSync('1\n00:00:01,000 --> 00:00:02,000\nHi\n');
      expect(SubtitlePathGuard.isAllowedPath(safe, [tempRoot]), isTrue);

      final traversal = p.join(tempRoot.path, '..', 'secret.txt');
      expect(SubtitlePathGuard.isAllowedPath(traversal, [tempRoot]), isFalse);
      expect(
        SubtitlePathGuard.isAllowedPath('$safe\u0000.txt', [tempRoot]),
        isFalse,
      );
      expect(SubtitlePathGuard.isAllowedPath('', [tempRoot]), isFalse);
    });

    test('readBoundedBytes passes under cap and throws above cap', () async {
      final okBytes = await SubtitlePathGuard.readBoundedBytes(
        Stream.value([1, 2, 3, 4]),
        maxBytes: 10,
      );
      expect(okBytes.length, 4);

      expect(
        () => SubtitlePathGuard.readBoundedBytes(
          Stream.value(List.filled(20, 0)),
          maxBytes: 10,
        ),
        throwsArgumentError,
      );
    });
  });
}
