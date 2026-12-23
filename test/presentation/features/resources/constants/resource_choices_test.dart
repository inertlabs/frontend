import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/presentation/features/resources/constants/resource_choices.dart';

void main() {
  group('ResourceChoices.itemForStatus', () {
    test('finds a status this app version knows', () {
      // WHEN/THEN
      expect(ResourceChoices.itemForStatus(2)?.value, 'Ordered');
    });

    test('finds nothing for a status this app version does not know', () {
      // WHEN/THEN
      expect(ResourceChoices.itemForStatus(99), isNull, reason: 'shown as no status, never as another one');
    });
  });

  group('ResourceChoices.itemForCondition', () {
    test('finds a condition this app version knows', () {
      // WHEN/THEN
      expect(ResourceChoices.itemForCondition(7)?.value, 'Broken');
    });

    test('finds nothing for a condition this app version does not know', () {
      // WHEN/THEN
      expect(ResourceChoices.itemForCondition(99), isNull, reason: 'shown as no condition, never as another one');
    });
  });
}
