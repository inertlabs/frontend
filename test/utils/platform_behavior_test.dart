import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/utils/platform_behavior.dart';

void main() {
  group('PlatformBehavior.showsDialogsFullScreenFor', () {
    bool givenScreen(Size size, {required TargetPlatform platform}) {
      debugDefaultTargetPlatformOverride = platform;
      return PlatformBehavior.showsDialogsFullScreenFor(size, isDesktopHost: PlatformBehavior.isDesktopHost);
    }

    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('a portrait tablet shows dialogs full screen', () {
      // WHEN
      final iPad = givenScreen(const Size(820, 1180), platform: TargetPlatform.iOS);
      final androidTablet = givenScreen(const Size(800, 1280), platform: TargetPlatform.android);

      // THEN
      expect(iPad, isTrue);
      expect(androidTablet, isTrue);
    });

    test('a landscape tablet keeps dialogs', () {
      // WHEN
      final fullScreen = givenScreen(const Size(1180, 820), platform: TargetPlatform.iOS);

      // THEN
      expect(fullScreen, isFalse);
    });

    test('a narrow desktop window keeps dialogs', () {
      // WHEN
      final fullScreen = givenScreen(const Size(820, 1180), platform: TargetPlatform.macOS);

      // THEN
      expect(fullScreen, isFalse, reason: 'Only tablets go full screen when upright, not browser windows');
    });

    test('a phone-width window shows dialogs full screen anywhere', () {
      // WHEN
      final fullScreen = givenScreen(const Size(390, 844), platform: TargetPlatform.macOS);

      // THEN
      expect(fullScreen, isTrue);
    });
  });
}
