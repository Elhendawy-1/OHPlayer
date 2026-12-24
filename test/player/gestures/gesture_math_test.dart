import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/player/gestures/gesture_math.dart';

void main() {
  group('GestureMath', () {
    test('brightness increases on swipe up and clamps within [-0.5, 1.0]', () {
      final up = GestureMath.computeBrightness(
        current: 0.5,
        deltaY: -100,
        viewportHeight: 700,
      );
      expect(up, greaterThan(0.5));
      expect(up, lessThanOrEqualTo(GestureMath.maxBrightness));

      final clampedMax = GestureMath.computeBrightness(
        current: 0.9,
        deltaY: -900,
        viewportHeight: 700,
      );
      expect(clampedMax, GestureMath.maxBrightness);

      final clampedMin = GestureMath.computeBrightness(
        current: -0.3,
        deltaY: 900,
        viewportHeight: 700,
      );
      expect(clampedMin, GestureMath.minBrightness);
    });

    test('brightness window value and extra-dim alpha', () {
      expect(GestureMath.brightnessToWindowValue(-0.4), 0.01);
      expect(GestureMath.brightnessToWindowValue(0.7), 0.7);
      expect(GestureMath.brightnessToWindowValue(1.5), 1.0);

      expect(GestureMath.brightnessToExtraDimAlpha(0.2), 0.0);
      expect(GestureMath.brightnessToExtraDimAlpha(0.0), 0.0);
      expect(GestureMath.brightnessToExtraDimAlpha(-0.3), closeTo(0.3, 0.001));
      expect(GestureMath.brightnessToExtraDimAlpha(-0.9), 0.55);
    });

    test('volume respects allowBoost cap (100 vs 200)', () {
      final capped = GestureMath.computeVolumePercent(
        currentPercent: 80,
        deltaY: -500,
        viewportHeight: 600,
        allowBoost: false,
      );
      expect(capped, 100);

      final boosted = GestureMath.computeVolumePercent(
        currentPercent: 80,
        deltaY: -500,
        viewportHeight: 600,
        allowBoost: true,
      );
      expect(boosted, greaterThan(100));
      expect(boosted, lessThanOrEqualTo(200));

      final zeroed = GestureMath.computeVolumePercent(
        currentPercent: 20,
        deltaY: 500,
        viewportHeight: 600,
        allowBoost: true,
      );
      expect(zeroed, 0);
    });

    test('horizontal seek delta clamps fullSwipeMs between 15s and 90s', () {
      // Short video (30s): duration/3 = 10s -> clamped to 15s
      final shortDelta = GestureMath.computeHorizontalSeekDeltaMs(
        deltaX: 500,
        viewportWidth: 500,
        durationMs: 30000,
      );
      expect(shortDelta, 15000);

      // Long movie (2h = 7,200,000ms): clamped to 90s
      final longDelta = GestureMath.computeHorizontalSeekDeltaMs(
        deltaX: 500,
        viewportWidth: 500,
        durationMs: 7200000,
      );
      expect(longDelta, 90000);

      // Unknown duration: defaults to 60s full swipe
      final unknownDelta = GestureMath.computeHorizontalSeekDeltaMs(
        deltaX: -250,
        viewportWidth: 500,
        durationMs: 0,
      );
      expect(unknownDelta, -30000);
    });

    test('zoom and pan clamping', () {
      expect(GestureMath.clampZoomScale(0.1), GestureMath.minZoom);
      expect(GestureMath.clampZoomScale(2.5), 2.5);
      expect(GestureMath.clampZoomScale(9.0), GestureMath.maxZoom);

      final noPan = GestureMath.clampPanOffset(
        offsetX: 120,
        offsetY: -80,
        scale: 1.0,
        width: 400,
        height: 800,
      );
      expect(noPan.x, 0.0);
      expect(noPan.y, 0.0);

      final clamped = GestureMath.clampPanOffset(
        offsetX: 500,
        offsetY: -900,
        scale: 2.0,
        width: 400,
        height: 800,
      );
      expect(clamped.x, 200.0);
      expect(clamped.y, -400.0);
    });

    test('curved edge zone detection', () {
      expect(
        GestureMath.isInCurvedEdgeZone(x: 10, viewportWidth: 400, marginPx: 20),
        isTrue,
      );
      expect(
        GestureMath.isInCurvedEdgeZone(
            x: 390, viewportWidth: 400, marginPx: 20),
        isTrue,
      );
      expect(
        GestureMath.isInCurvedEdgeZone(
            x: 200, viewportWidth: 400, marginPx: 20),
        isFalse,
      );
    });
  });
}
