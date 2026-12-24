import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/player/tracks/track_label_formatter.dart';

void main() {
  group('TrackLabelFormatter', () {
    test('formats audio track labels with language, codec, and channels', () {
      expect(
        TrackLabelFormatter.formatAudioTrackLabel(
          language: 'ar',
          codec: 'audio/ac3',
          channelCount: 6,
          fallbackIndex: 1,
        ),
        'Arabic · AC3 · 5.1',
      );
      expect(
        TrackLabelFormatter.formatAudioTrackLabel(
          label: 'Director Commentary',
          codec: 'aac',
          channelCount: 2,
          fallbackIndex: 2,
        ),
        'Director Commentary · AAC · Stereo',
      );
      expect(
        TrackLabelFormatter.formatAudioTrackLabel(
          language: 'und',
          fallbackIndex: 3,
        ),
        'Audio 3',
      );
    });

    test('formats subtitle track labels cleanly', () {
      expect(
        TrackLabelFormatter.formatSubtitleTrackLabel(
          language: 'ar',
          fallbackIndex: 1,
        ),
        'Arabic (AR)',
      );
      expect(
        TrackLabelFormatter.formatSubtitleTrackLabel(
          label: 'Arabic Full',
          language: 'ar',
          fallbackIndex: 1,
        ),
        'Arabic Full (AR)',
      );
      expect(
        TrackLabelFormatter.formatSubtitleTrackLabel(fallbackIndex: 2),
        'Track 2',
      );
    });
  });
}
