import 'dart:math' as math;

import 'package:flutter/foundation.dart';

enum OemVendor {
  apple,
  samsung,
  xiaomi,
  oppoRealme,
  vivo,
  google,
  web,
  other;

  static OemVendor fromManufacturer(String manufacturer, {bool isWeb = false}) {
    if (isWeb) return OemVendor.web;
    final normalized = manufacturer.trim().toLowerCase();
    if (normalized.contains('apple')) return OemVendor.apple;
    if (normalized.contains('samsung')) return OemVendor.samsung;
    if (normalized.contains('xiaomi') ||
        normalized.contains('redmi') ||
        normalized.contains('poco')) {
      return OemVendor.xiaomi;
    }
    if (normalized.contains('oppo') ||
        normalized.contains('realme') ||
        normalized.contains('oneplus')) {
      return OemVendor.oppoRealme;
    }
    if (normalized.contains('vivo') || normalized.contains('iqoo')) {
      return OemVendor.vivo;
    }
    if (normalized.contains('google')) return OemVendor.google;
    return OemVendor.other;
  }
}

class DeviceCapabilities {
  const DeviceCapabilities({
    required this.refreshRateHz,
    this.widthPx = 0,
    this.heightPx = 0,
    required this.supportsHdr,
    this.supportsHdr10Plus = false,
    required this.supportsPip,
    required this.isFlagship,
    required this.hasStylus,
    required this.osLabel,
    required this.platformName,
    this.manufacturer = 'Unknown',
    required this.deviceModel,
    this.oemVendor = OemVendor.other,
    this.audioEngineLabel = 'libmpv + FFmpeg',
  });

  final int refreshRateHz;
  final int widthPx;
  final int heightPx;
  final bool supportsHdr;
  final bool supportsHdr10Plus;
  final bool supportsPip;
  final bool isFlagship;
  final bool hasStylus;
  final String osLabel;
  final String platformName;
  final String manufacturer;
  final String deviceModel;
  final OemVendor oemVendor;
  final String audioEngineLabel;

  String get resolutionLabel {
    if (widthPx <= 0 || heightPx <= 0) return 'Responsive';
    return '${math.min(widthPx, heightPx)}×${math.max(widthPx, heightPx)}';
  }

  String get refreshRateLabel {
    return '${refreshRateHz}Hz${refreshRateHz >= 90 ? ' · Adaptive' : ''}';
  }

  factory DeviceCapabilities.fallback() {
    if (kIsWeb) {
      return const DeviceCapabilities(
        refreshRateHz: 60,
        widthPx: 0,
        heightPx: 0,
        supportsHdr: false,
        supportsHdr10Plus: false,
        supportsPip: false,
        isFlagship: false,
        hasStylus: false,
        osLabel: 'Web Preview',
        platformName: 'web',
        manufacturer: 'Browser',
        deviceModel: 'Web QA',
        oemVendor: OemVendor.web,
        audioEngineLabel: 'Web QA Preview',
      );
    }
    final platform = defaultTargetPlatform;
    final isAndroid = platform == TargetPlatform.android;
    final isIos = platform == TargetPlatform.iOS;
    return DeviceCapabilities(
      refreshRateHz: 60,
      widthPx: 0,
      heightPx: 0,
      supportsHdr: false,
      supportsHdr10Plus: false,
      supportsPip: isAndroid,
      isFlagship: false,
      hasStylus: false,
      osLabel: platform.name,
      platformName: isIos ? 'ios' : (isAndroid ? 'android' : platform.name),
      manufacturer: isIos ? 'Apple' : 'Unknown',
      deviceModel: 'Unknown',
      oemVendor: isIos ? OemVendor.apple : OemVendor.other,
      audioEngineLabel: 'libmpv + FFmpeg',
    );
  }

  factory DeviceCapabilities.fromMap(Map<dynamic, dynamic> map) {
    final platformName = map['platformName'] as String? ??
        (kIsWeb ? 'web' : defaultTargetPlatform.name);
    final manufacturer = map['manufacturer'] as String? ??
        (platformName == 'ios' ? 'Apple' : 'Unknown');
    final supportsHdr = map['supportsHdr'] as bool? ?? false;
    return DeviceCapabilities(
      refreshRateHz: (map['refreshRateHz'] as num?)?.round() ?? 60,
      widthPx: (map['widthPx'] as num?)?.round() ?? 0,
      heightPx: (map['heightPx'] as num?)?.round() ?? 0,
      supportsHdr: supportsHdr,
      supportsHdr10Plus: map['supportsHdr10Plus'] as bool? ?? false,
      supportsPip: map['supportsPip'] as bool? ?? false,
      isFlagship: map['isFlagship'] as bool? ?? false,
      hasStylus: map['hasStylus'] as bool? ?? false,
      osLabel: map['osLabel'] as String? ?? platformName,
      platformName: platformName,
      manufacturer: manufacturer,
      deviceModel: map['deviceModel'] as String? ?? 'Unknown',
      oemVendor: OemVendor.fromManufacturer(
        manufacturer,
        isWeb: platformName == 'web',
      ),
      audioEngineLabel:
          map['audioEngineLabel'] as String? ?? 'libmpv + FFmpeg',
    );
  }
}
