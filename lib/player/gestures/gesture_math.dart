import '../../core/config/player_gesture_config.dart';
import '../skip/custom_skip_controller.dart';

enum VerticalDragZone { volume, brightness }

class GestureMath {
  const GestureMath._();

  static const double minBrightness = -0.5; // Extra-dim dark veil below system min
  static const double maxBrightness = 1.0;
  static const double minZoom = 0.5;
  static const double maxZoom = 4.0;

  static VerticalDragZone resolveVerticalDragZone({
    required double x,
    required double viewportWidth,
  }) {
    return x >= viewportWidth / 2.0
        ? VerticalDragZone.volume
        : VerticalDragZone.brightness;
  }

  static VerticalSwipeAction resolveVerticalSwipeAction({
    required double x,
    required double viewportWidth,
    required VerticalSwipeAction leftAction,
    required VerticalSwipeAction rightAction,
  }) {
    return x >= viewportWidth / 2.0 ? rightAction : leftAction;
  }

  static double computeSwipeZoom({
    required double currentScale,
    required double delta,
    required double viewportExtent,
    required bool invertSign,
  }) {
    if (viewportExtent <= 0) return currentScale.clamp(1.0, maxZoom);
    final signed = invertSign ? -delta : delta;
    final next =
        currentScale + (signed / (viewportExtent * 0.72)) * (maxZoom - 1.0);
    return next.clamp(1.0, maxZoom);
  }

  static double computeGestureSpeed({
    required double currentSpeed,
    required double delta,
    required double viewportExtent,
    required bool invertSign,
  }) {
    if (viewportExtent <= 0) return currentSpeed.clamp(0.25, 3.0);
    final signed = invertSign ? -delta : delta;
    final next = currentSpeed + (signed / (viewportExtent * 0.75)) * 2.75;
    return next.clamp(0.25, 3.0);
  }

  static double snapGestureSpeed(double raw) {
    return ((raw.clamp(0.25, 3.0) * 20.0).round() / 20.0).clamp(0.25, 3.0);
  }

  static int computeVerticalSeekDeltaMs({
    required double deltaY,
    required double viewportHeight,
    required int durationMs,
  }) {
    if (viewportHeight <= 0) return 0;
    final fullSwipeMs = durationMs > 0
        ? (durationMs ~/ 3).clamp(15000, 90000)
        : 60000;
    return ((-deltaY / viewportHeight) * fullSwipeMs).round();
  }

  static SkipDirection resolveDoubleTapSkipDirection({
    required double x,
    required double viewportWidth,
  }) {
    return x >= viewportWidth / 2.0
        ? SkipDirection.forward
        : SkipDirection.backward;
  }

  static double computeBrightness({
    required double current,
    required double deltaY,
    required double viewportHeight,
  }) {
    if (viewportHeight <= 0) {
      return current.clamp(minBrightness, maxBrightness);
    }
    final deltaFraction =
        (-deltaY / (viewportHeight * 0.7)) * (maxBrightness - minBrightness);
    return (current + deltaFraction).clamp(minBrightness, maxBrightness);
  }

  static double computeVolumePercentFloat({
    required double currentPercent,
    required double deltaY,
    required double viewportHeight,
    required bool allowBoost,
  }) {
    final maxVol = (allowBoost ? 200 : 100).toDouble();
    if (viewportHeight <= 0) return currentPercent.clamp(0.0, maxVol);
    final delta = (-deltaY / (viewportHeight * 0.65)) * 100.0;
    return (currentPercent + delta).clamp(0.0, maxVol);
  }

  static int computeVolumePercent({
    required int currentPercent,
    required double deltaY,
    required double viewportHeight,
    required bool allowBoost,
  }) {
    return computeVolumePercentFloat(
      currentPercent: currentPercent.toDouble(),
      deltaY: deltaY,
      viewportHeight: viewportHeight,
      allowBoost: allowBoost,
    ).round();
  }

  static int computeHorizontalSeekDeltaMs({
    required double deltaX,
    required double viewportWidth,
    required int durationMs,
  }) {
    if (viewportWidth <= 0) return 0;
    final fullSwipeMs = durationMs > 0
        ? (durationMs ~/ 3).clamp(15000, 90000)
        : 60000;
    return ((deltaX / viewportWidth) * fullSwipeMs).round();
  }

  static double clampZoomScale(double scale) => scale.clamp(minZoom, maxZoom);

  static ({double x, double y}) clampPanOffset({
    required double offsetX,
    required double offsetY,
    required double scale,
    required double width,
    required double height,
  }) {
    if (scale <= 1.0 || width <= 0 || height <= 0) {
      return (x: 0.0, y: 0.0);
    }
    final maxX = (width * (scale - 1.0)) / 2.0;
    final maxY = (height * (scale - 1.0)) / 2.0;
    return (
      x: offsetX.clamp(-maxX, maxX),
      y: offsetY.clamp(-maxY, maxY),
    );
  }

  static bool isInCurvedEdgeZone({
    required double x,
    required double viewportWidth,
    required double marginPx,
  }) {
    if (viewportWidth <= 0) return false;
    return x < marginPx || x > (viewportWidth - marginPx);
  }

  static double brightnessToWindowValue(double level) =>
      level.clamp(0.01, 1.0);

  static double brightnessToExtraDimAlpha(double level) =>
      level < 0.0 ? (-level).clamp(0.0, 0.55) : 0.0;
}
