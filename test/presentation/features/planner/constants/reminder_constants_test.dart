import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/presentation/features/planner/constants/reminder_constants.dart';

void main() {
  group('ReminderConstants.typeItemsFor', () {
    test('offers every type the platform delivers', () {
      // WHEN
      final items = ReminderConstants.typeItemsFor([1, 3], current: 1);

      // THEN
      expect(items.map((item) => item.value), ['Email', 'Push']);
    });

    test('keeps the type the student chose when the platform does not deliver it', () {
      // WHEN
      final items = ReminderConstants.typeItemsFor([1], current: 3);

      // THEN
      expect(
        items.map((item) => item.value),
        ['Email', 'Push'],
        reason: 'a push reminder still reads as Push while push is disabled, never as Email',
      );
    });

    test('offers only delivered types for a type the platform delivers', () {
      // WHEN
      final items = ReminderConstants.typeItemsFor([1], current: 1);

      // THEN
      expect(items.map((item) => item.value), ['Email']);
    });
  });

  group('ReminderConstants.newReminderType', () {
    test("starts on the student's default type when it's delivered", () {
      // WHEN/THEN
      expect(ReminderConstants.newReminderType(3, [1, 3]), 3);
    });

    test('starts on a delivered type while the default is not delivered', () {
      // WHEN/THEN
      expect(ReminderConstants.newReminderType(3, [1]), 1, reason: 'Email while push is disabled');
    });
  });
}
