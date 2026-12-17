import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/core/contrast_service.dart';
import 'package:heliumapp/utils/color_helpers.dart';

void main() {
  group('HeliumColors', () {
    group('hexToColor', () {
      test('converts hex to Color', () {
        expect(HeliumColors.hexToColor('#FF5733'), const Color(0xFFFF5733));
        expect(HeliumColors.hexToColor('4CAF50'), const Color(0xFF4CAF50));
        expect(HeliumColors.hexToColor('#F00'), const Color(0xFFFF0000));
        expect(HeliumColors.hexToColor('0F0'), const Color(0xFF00FF00));
        expect(HeliumColors.hexToColor('#abcdef'), const Color(0xFFABCDEF));
        expect(HeliumColors.hexToColor('#AbCdEf'), const Color(0xFFABCDEF));
      });
    });

    group('colorToHex', () {
      test('converts Color to hex string', () {
        expect(HeliumColors.colorToHex(const Color(0xFFFF5733)), '#ff5733');
        expect(HeliumColors.colorToHex(const Color(0xFFFFFFFF)), '#ffffff');
        expect(HeliumColors.colorToHex(const Color(0xFF000000)), '#000000');
      });

      test('ignores alpha channel in output', () {
        final hex = HeliumColors.colorToHex(const Color(0x80FF5733));
        expect(hex.length, 7);
        expect(hex.startsWith('#'), isTrue);
      });
    });

    group('getRandomColor', () {
      test('returns a color from preferredColors list', () {
        final color = HeliumColors.getRandomColor();
        expect(HeliumColors.preferredColors.contains(color), isTrue);
      });

      test('returns different colors on multiple calls', () {
        final colors = <Color>{};
        for (int i = 0; i < 100; i++) {
          colors.add(HeliumColors.getRandomColor());
        }
        expect(colors.length, greaterThan(1));
      });
    });

    group('getColorForPriority', () {
      test('returns gradient from green (low) to red (high)', () {
        expect(HeliumColors.getColorForPriority(1), const Color(0xff6FCC43));
        expect(HeliumColors.getColorForPriority(50), const Color(0xffD9DF1E));
        expect(HeliumColors.getColorForPriority(100), const Color(0xffD92727));
      });

      test('clamps out-of-range values', () {
        expect(HeliumColors.getColorForPriority(0), const Color(0xff6FCC43));
        expect(HeliumColors.getColorForPriority(150), const Color(0xffD92727));
      });
    });

    group('contrastingTextColor', () {
      test('returns black for light backgrounds', () {
        expect(HeliumColors.contrastingTextColor(Colors.white), Colors.black);
        expect(HeliumColors.contrastingTextColor(Colors.yellow), Colors.black);
        expect(HeliumColors.contrastingTextColor(const Color(0xFFFFFF00)), Colors.black);
        expect(HeliumColors.contrastingTextColor(const Color(0xFFCCCCCC)), Colors.black);
      });

      test('returns white for dark backgrounds', () {
        expect(HeliumColors.contrastingTextColor(Colors.black), Colors.white);
        expect(HeliumColors.contrastingTextColor(const Color(0xFF333333)), Colors.white);
        expect(HeliumColors.contrastingTextColor(Colors.blue), Colors.white);
        expect(HeliumColors.contrastingTextColor(const Color(0xFF800000)), Colors.white);
      });

      test('handles mid-luminance colors appropriately', () {
        expect(HeliumColors.contrastingTextColor(Colors.red), Colors.white);
        expect(HeliumColors.contrastingTextColor(const Color(0xFF90EE90)), Colors.black);
      });

      test('picks whichever of black or white reads better when the OS asks for increased contrast', () {
        ContrastService().init(true);
        addTearDown(() => ContrastService().init(false));

        expect(
          HeliumColors.contrastingTextColor(Colors.red),
          Colors.black,
          reason: 'black reads at 5.3:1 on red where white only reaches 4.0:1',
        );
        expect(
          HeliumColors.contrastingTextColor(Colors.blue),
          Colors.black,
          reason: 'black reads at 6.4:1 on blue where white only reaches 3.3:1',
        );
        expect(HeliumColors.contrastingTextColor(Colors.black), Colors.white);
      });
    });
  });

  group('ContrastingColor extension', () {
    test('returns same results as static method', () {
      expect(Colors.white.contrasting, Colors.black);
      expect(Colors.black.contrasting, Colors.white);
      expect(Colors.yellow.contrasting, Colors.black);
      expect(Colors.blue.contrasting, Colors.white);
    });
  });

  group('BadgeColors', () {
    final colorScheme = ThemeData.light().colorScheme;

    void expectBlend(Color result, Color color, double ratio) {
      final surface = colorScheme.surface;
      expect(result.a, closeTo(1.0, 0.001));
      expect(result.r, closeTo(surface.r + (color.r - surface.r) * ratio, 0.001));
      expect(result.g, closeTo(surface.g + (color.g - surface.g) * ratio, 0.001));
      expect(result.b, closeTo(surface.b + (color.b - surface.b) * ratio, 0.001));
    }

    test('background blends 15% of the color into the surface', () {
      // WHEN
      final result = BadgeColors.backgroundForScheme(colorScheme, Colors.red);

      // THEN
      expectBlend(result, Colors.red, 0.15);
    });

    test('border blends 35% of the color into the surface', () {
      // WHEN
      final result = BadgeColors.borderForScheme(colorScheme, Colors.red);

      // THEN
      expectBlend(result, Colors.red, 0.35);
    });
  });
}
