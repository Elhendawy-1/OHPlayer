import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/capability/device_capabilities.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/theme/oh_theme.dart';

void main() {
  group('DecoderMode', () {
    test('uses mediacodec-copy for Android HW mode and clean fallbacks', () {
      expect(DecoderMode.autoHwPlus.mpvHwdec, 'auto-safe');
      expect(DecoderMode.hardware.mpvHwdec, 'mediacodec-copy');
      expect(DecoderMode.software.mpvHwdec, 'no');
      expect(DecoderMode.autoHwPlus.explicitMpvHwdec, isNull);
      expect(DecoderMode.hardware.explicitMpvHwdec, 'mediacodec-copy');
      expect(DecoderMode.software.explicitMpvHwdec, 'no');
    });

    test('shortLabel and next cycle cleanly', () {
      expect(DecoderMode.autoHwPlus.shortLabel, 'HW+');
      expect(DecoderMode.software.shortLabel, 'SW');
      expect(DecoderMode.hardware.shortLabel, 'HW');
      expect(DecoderMode.autoHwPlus.next(), DecoderMode.software);
      expect(DecoderMode.software.next(), DecoderMode.hardware);
      expect(DecoderMode.hardware.next(), DecoderMode.autoHwPlus);
    });
  });

  group('VideoResizeMode and FlipMode', () {
    test('VideoResizeMode cycles fit -> crop -> stretch -> fit', () {
      expect(VideoResizeMode.fit.next(), VideoResizeMode.crop);
      expect(VideoResizeMode.crop.next(), VideoResizeMode.stretch);
      expect(VideoResizeMode.stretch.next(), VideoResizeMode.fit);
    });

    test('FlipMode exposes scale signs and cycles', () {
      expect(FlipMode.none.scaleXSign, 1.0);
      expect(FlipMode.none.scaleYSign, 1.0);
      expect(FlipMode.horizontal.scaleXSign, -1.0);
      expect(FlipMode.horizontal.scaleYSign, 1.0);
      expect(FlipMode.vertical.scaleXSign, 1.0);
      expect(FlipMode.vertical.scaleYSign, -1.0);
      expect(FlipMode.both.scaleXSign, -1.0);
      expect(FlipMode.both.scaleYSign, -1.0);
      expect(FlipMode.none.next(), FlipMode.horizontal);
      expect(FlipMode.horizontal.next(), FlipMode.vertical);
      expect(FlipMode.vertical.next(), FlipMode.both);
      expect(FlipMode.both.next(), FlipMode.none);
    });
  });

  group('DeviceCapabilities', () {
    test('parses native map and computes resolution/refresh labels', () {
      final caps = DeviceCapabilities.fromMap({
        'refreshRateHz': 120,
        'widthPx': 1440,
        'heightPx': 3088,
        'supportsHdr': true,
        'supportsHdr10Plus': true,
        'supportsPip': true,
        'isFlagship': true,
        'hasStylus': true,
        'osLabel': 'Android 15 (API 35)',
        'platformName': 'android',
        'manufacturer': 'Samsung',
        'deviceModel': 'Samsung SM-S918B',
      });
      expect(caps.oemVendor, OemVendor.samsung);
      expect(caps.resolutionLabel, '1440×3088');
      expect(caps.refreshRateLabel, '120Hz · Adaptive');
      expect(caps.isFlagship, isTrue);
      expect(caps.hasStylus, isTrue);
    });

    test('recognizes Android OEM vendors cleanly', () {
      expect(OemVendor.fromManufacturer('Samsung'), OemVendor.samsung);
      expect(OemVendor.fromManufacturer('Xiaomi'), OemVendor.xiaomi);
      expect(OemVendor.fromManufacturer('OnePlus'), OemVendor.oppoRealme);
      expect(OemVendor.fromManufacturer('Google'), OemVendor.google);
      expect(OemVendor.fromManufacturer('UnknownOEM'), OemVendor.other);
    });
  });

  group('AccentPreset OLED themes', () {
    test('all 9 presets round-trip via fromKey with bright OLED colors', () {
      expect(AccentPreset.values.length, 9);
      final seenColors = <int>{};
      for (final preset in AccentPreset.values) {
        expect(AccentPreset.fromKey(preset.key), preset);
        final color = preset.color;
        expect(seenColors.add(color.toARGB32()), isTrue);
        expect(color.computeLuminance(), greaterThan(0.18));
      }
      expect(AccentPreset.fromKey('unknown'), AccentPreset.galaxyBlue);
    });
  });
}
