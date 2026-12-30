import 'dart:math' as math;

enum OemVendor {
  samsung,
  xiaomi,
  oppoRealme,
  vivo,
  google,
  other;

  static OemVendor fromManufacturer(String manufacturer) {
    final normalized = manufacturer.trim().toLowerCase();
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
    return const DeviceCapabilities(
      refreshRateHz: 60,
      widthPx: 0,
      heightPx: 0,
      supportsHdr: false,
      supportsHdr10Plus: false,
      supportsPip: true,
      isFlagship: false,
      hasStylus: false,
      osLabel: 'Android',
      platformName: 'android',
      manufacturer: 'Unknown',
      deviceModel: 'Unknown',
      oemVendor: OemVendor.other,
      audioEngineLabel: 'libmpv + FFmpeg',
    );
  }

  factory DeviceCapabilities.fromMap(Map<dynamic, dynamic> map) {
    final platformName = map['platformName'] as String? ?? 'android';
    final manufacturer = map['manufacturer'] as String? ?? 'Unknown';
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
      osLabel: map['osLabel'] as String? ?? 'Android',
      platformName: platformName,
      manufacturer: manufacturer,
      deviceModel: map['deviceModel'] as String? ?? 'Unknown',
      oemVendor: OemVendor.fromManufacturer(manufacturer),
      audioEngineLabel:
          map['audioEngineLabel'] as String? ?? 'libmpv + FFmpeg',
    );
  }
}
