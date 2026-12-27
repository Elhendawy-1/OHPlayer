import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_volume_controller/flutter_volume_controller.dart';
import 'package:screen_brightness/screen_brightness.dart';

abstract class SystemHardwareController {
  Future<double?> getBrightness();
  Future<void> setBrightness(double value);
  Future<void> resetBrightness();
  Future<int?> getVolumePercent();
  Future<void> setVolumePercent(int percent);
  Future<void> setShowSystemVolumeUi(bool show);

  /// Emits hardware volume changes (`0..100`) triggered by physical device buttons.
  Stream<int> get volumePercentStream => const Stream<int>.empty();
}

class DeviceSystemHardwareController implements SystemHardwareController {
  StreamController<int>? _volumeCtrl;
  bool _listenerAttached = false;

  @override
  Stream<int> get volumePercentStream {
    if (kIsWeb) return const Stream<int>.empty();
    _volumeCtrl ??= StreamController<int>.broadcast(
      onListen: _attachVolumeListener,
      onCancel: _detachVolumeListener,
    );
    return _volumeCtrl!.stream;
  }

  void _attachVolumeListener() {
    if (kIsWeb || _listenerAttached) return;
    _listenerAttached = true;
    try {
      FlutterVolumeController.addListener((volume) {
        final pct = (volume * 100.0).round().clamp(0, 100);
        if (_volumeCtrl != null && !_volumeCtrl!.isClosed) {
          _volumeCtrl!.add(pct);
        }
      }, emitOnStart: false);
    } catch (_) {
      _listenerAttached = false;
    }
  }

  void _detachVolumeListener() {
    if (kIsWeb || !_listenerAttached) return;
    _listenerAttached = false;
    try {
      FlutterVolumeController.removeListener();
    } catch (_) {}
  }

  @override
  Future<double?> getBrightness() async {
    if (kIsWeb) return null;
    try {
      return await ScreenBrightness.instance.application;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> setBrightness(double value) async {
    if (kIsWeb) return;
    try {
      await ScreenBrightness.instance
          .setApplicationScreenBrightness(value.clamp(0.01, 1.0));
    } catch (_) {}
  }

  @override
  Future<void> resetBrightness() async {
    if (kIsWeb) return;
    try {
      await ScreenBrightness.instance.resetApplicationScreenBrightness();
    } catch (_) {}
  }

  @override
  Future<int?> getVolumePercent() async {
    if (kIsWeb) return null;
    try {
      final vol = await FlutterVolumeController.getVolume();
      if (vol == null) return null;
      return (vol * 100.0).round().clamp(0, 100);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> setVolumePercent(int percent) async {
    if (kIsWeb) return;
    try {
      await FlutterVolumeController.setVolume(
        (percent.clamp(0, 100)) / 100.0,
      );
    } catch (_) {}
  }

  @override
  Future<void> setShowSystemVolumeUi(bool show) async {
    if (kIsWeb) return;
    try {
      await FlutterVolumeController.updateShowSystemUI(show);
    } catch (_) {}
  }
}

class NoopSystemHardwareController implements SystemHardwareController {
  NoopSystemHardwareController({
    this.brightness = 0.65,
    this.volumePercent = 70,
  });

  double brightness;
  int volumePercent;
  bool showSystemVolumeUi = true;
  bool resetCalled = false;

  final StreamController<int> _volumeCtrl = StreamController<int>.broadcast();

  @override
  Stream<int> get volumePercentStream => _volumeCtrl.stream;

  void emitHardwareVolume(int percent) {
    final safe = percent.clamp(0, 100);
    volumePercent = safe;
    if (!_volumeCtrl.isClosed) {
      _volumeCtrl.add(safe);
    }
  }

  @override
  Future<double?> getBrightness() async => brightness;

  @override
  Future<void> setBrightness(double value) async {
    brightness = value.clamp(0.01, 1.0);
  }

  @override
  Future<void> resetBrightness() async {
    resetCalled = true;
  }

  @override
  Future<int?> getVolumePercent() async => volumePercent;

  @override
  Future<void> setVolumePercent(int percent) async {
    volumePercent = percent.clamp(0, 100);
  }

  @override
  Future<void> setShowSystemVolumeUi(bool show) async {
    showSystemVolumeUi = show;
  }
}
