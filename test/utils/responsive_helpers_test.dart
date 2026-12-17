import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/utils/responsive_helpers.dart';

void main() {
  group('Responsive.getDeviceTypeFromSize', () {
    test('returns tablet for width >= 600 and < 1024', () {
      expect(Responsive.getDeviceTypeFromSize(const Size(600, 800)), DeviceType.tablet);
      expect(Responsive.getDeviceTypeFromSize(const Size(768, 1024)), DeviceType.tablet);
      expect(Responsive.getDeviceTypeFromSize(const Size(1023, 1366)), DeviceType.tablet);
    });

    test('returns desktop for width >= 1024', () {
      expect(Responsive.getDeviceTypeFromSize(const Size(1024, 768)), DeviceType.desktop);
      expect(Responsive.getDeviceTypeFromSize(const Size(1920, 1080)), DeviceType.desktop);
      expect(Responsive.getDeviceTypeFromSize(const Size(2560, 1440)), DeviceType.desktop);
    });

    test('handles boundary values correctly', () {
      expect(Responsive.getDeviceTypeFromSize(const Size(599.9, 800)), DeviceType.mobile);
      expect(Responsive.getDeviceTypeFromSize(const Size(600.0, 800)), DeviceType.tablet);
      expect(Responsive.getDeviceTypeFromSize(const Size(1023.9, 800)), DeviceType.tablet);
      expect(Responsive.getDeviceTypeFromSize(const Size(1024.0, 800)), DeviceType.desktop);
    });
  });

  group('Responsive by size', () {
    test('isMobileWidth returns true for mobile width', () {
      expect(Responsive.isMobileWidth(400), isTrue);
      expect(Responsive.isTabletWidth(400), isFalse);
      expect(Responsive.isDesktopWidth(400), isFalse);
    });

    test('isTabletWidth returns true for tablet width', () {
      expect(Responsive.isMobileWidth(800), isFalse);
      expect(Responsive.isTabletWidth(800), isTrue);
      expect(Responsive.isDesktopWidth(800), isFalse);
    });

    test('isDesktopWidth returns true for desktop width', () {
      expect(Responsive.isMobileWidth(1440), isFalse);
      expect(Responsive.isTabletWidth(1440), isFalse);
      expect(Responsive.isDesktopWidth(1440), isTrue);
    });

    test('getDeviceTypeFromSize returns correct device type', () {
      expect(Responsive.getDeviceTypeFromSize(const Size(400, 800)), DeviceType.mobile);
    });

    test('getIconSizeForDeviceType returns default values for each device type', () {
      expect(Responsive.getIconSizeForDeviceType(Responsive.getDeviceTypeFromSize(const Size(400, 800))), 24.0);
      expect(Responsive.getIconSizeForDeviceType(Responsive.getDeviceTypeFromSize(const Size(800, 1024))), 28.0);
      expect(Responsive.getIconSizeForDeviceType(Responsive.getDeviceTypeFromSize(const Size(1440, 900))), 32.0);
    });

    test('getIconSizeForDeviceType returns custom values when provided', () {
      expect(
        Responsive.getIconSizeForDeviceType(Responsive.getDeviceTypeFromSize(const Size(400, 800)), mobile: 16.0),
        16.0,
      );
    });

    test('getFontSizeForSize returns correct size for mobile', () {
      expect(Responsive.getFontSizeForSize(const Size(400, 800), mobile: 14.0), 14.0);
    });

    test('getFontSizeForSize falls back correctly', () {
      const desktop = Size(1440, 900);

      expect(Responsive.getFontSizeForSize(desktop, mobile: 14.0), 14.0);
      expect(Responsive.getFontSizeForSize(desktop, mobile: 14.0, tablet: 16.0), 16.0);
      expect(Responsive.getFontSizeForSize(desktop, mobile: 14.0, tablet: 16.0, desktop: 18.0), 18.0);
    });

    test('getDialogWidthForSize returns percentage width for mobile', () {
      expect(Responsive.getDialogWidthForSize(const Size(400, 800)), 360.0);
    });

    test('getDialogWidthForSize returns fixed width for non-mobile', () {
      expect(Responsive.getDialogWidthForSize(const Size(1024, 768)), 350.0);
    });
  });

  group('Responsive.isPortraitTabletForSize', () {
    test('a tablet held upright is a portrait tablet', () {
      // WHEN
      final iPadMini = Responsive.isPortraitTabletForSize(const Size(744, 1133));
      final iPadPro = Responsive.isPortraitTabletForSize(const Size(1024, 1366));

      // THEN
      expect(iPadMini, isTrue);
      expect(iPadPro, isTrue);
    });

    test('a phone or a landscape screen is not', () {
      // WHEN
      final phone = Responsive.isPortraitTabletForSize(const Size(390, 844));
      final landscape = Responsive.isPortraitTabletForSize(const Size(1180, 820));

      // THEN
      expect(phone, isFalse);
      expect(landscape, isFalse);
    });
  });
}
