import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/presentation/ui/components/spinner_field.dart';

void main() {
  group('SpinnerField.cappedText', () {
    test('typing past the maximum caps the value at it', () {
      // WHEN
      final capped = SpinnerField.cappedText('500', minValue: 1, maxValue: 99);

      // THEN
      expect(capped, '99');
    });

    test('typing within the range keeps the value', () {
      // WHEN
      final capped = SpinnerField.cappedText('42', minValue: 1, maxValue: 99);

      // THEN
      expect(capped, isNull, reason: 'null leaves the typed 42 as it is');
    });
  });
}
