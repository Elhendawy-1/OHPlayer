import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/player_action_config.dart';
import 'package:oh_player/core/util/formatters.dart';

void main() {
  group('Formatters', () {
    test('formatDuration handles minutes and hours', () {
      expect(Formatters.formatDuration(const Duration(seconds: 65)), '01:05');
      expect(
        Formatters.formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '1:02:03',
      );
      expect(Formatters.formatDuration(const Duration(seconds: -5)), '00:00');
    });

    test('formatFileSize formats cleanly', () {
      expect(Formatters.formatFileSize(0), '0 B');
      expect(Formatters.formatFileSize(512), '512 B');
      expect(Formatters.formatFileSize(2048), '2 KB');
      expect(Formatters.formatFileSize(5 * 1024 * 1024), '5.0 MB');
      expect(Formatters.formatFileSize(2 * 1024 * 1024 * 1024), '2.00 GB');
    });

    test('cleanDisplayTitle removes extension and separators', () {
      expect(
        Formatters.cleanDisplayTitle('Dune.Part_Two.2024.4K.mkv'),
        'Dune Part Two 2024 4K',
      );
      expect(Formatters.cleanDisplayTitle('my_clip'), 'my clip');
    });

    test('ltrIsolate wraps text with Unicode isolates', () {
      expect(Formatters.ltrIsolate('-10s'), '\u2066-10s\u2069');
    });

    test('formatSkipLabel clamps and signs', () {
      expect(Formatters.formatSkipLabel(10, isForward: false), '-10s');
      expect(Formatters.formatSkipLabel(30, isForward: true), '+30s');
      expect(Formatters.formatSkipLabel(500, isForward: true), '+300s');
    });
  });

  group('PlayerActionButton', () {
    test('serialize and deserialize deduplicate and fallback', () {
      final raw = PlayerActionButton.serialize([
        PlayerActionButton.lock,
        PlayerActionButton.subtitles,
        PlayerActionButton.lock,
      ]);
      expect(raw, 'lock,subtitles');
      expect(
        PlayerActionButton.deserialize(raw),
        [PlayerActionButton.lock, PlayerActionButton.subtitles],
      );
      expect(
        PlayerActionButton.deserialize(''),
        PlayerActionButton.defaultOrder,
      );
      expect(
        PlayerActionButton.deserialize('invalid_key'),
        PlayerActionButton.defaultOrder,
      );
    });
  });
}
