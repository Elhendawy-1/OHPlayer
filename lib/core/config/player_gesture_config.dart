enum VerticalSwipeAction {
  brightness('brightness'),
  volume('volume'),
  zoom('zoom'),
  speed('speed'),
  seek('seek'),
  none('none');

  const VerticalSwipeAction(this.key);
  final String key;

  static VerticalSwipeAction fromKey(
    String? key, {
    required VerticalSwipeAction fallback,
  }) {
    if (key == null) return fallback;
    return VerticalSwipeAction.values.firstWhere(
      (e) => e.key == key,
      orElse: () => fallback,
    );
  }
}

enum HorizontalSwipeAction {
  seek('seek'),
  zoom('zoom'),
  speed('speed'),
  volume('volume'),
  brightness('brightness'),
  none('none');

  const HorizontalSwipeAction(this.key);
  final String key;

  static HorizontalSwipeAction fromKey(
    String? key, {
    HorizontalSwipeAction fallback = HorizontalSwipeAction.seek,
  }) {
    if (key == null) return fallback;
    return HorizontalSwipeAction.values.firstWhere(
      (e) => e.key == key,
      orElse: () => fallback,
    );
  }
}

class PlayerGestureDefaults {
  const PlayerGestureDefaults._();

  static const VerticalSwipeAction leftVertical =
      VerticalSwipeAction.brightness;
  static const VerticalSwipeAction rightVertical = VerticalSwipeAction.volume;
  static const HorizontalSwipeAction horizontal = HorizontalSwipeAction.seek;
  static const bool doubleTapSeekEnabled = true;
  static const bool pinchZoomEnabled = true;
  static const bool longPressSpeedEnabled = true;
}
