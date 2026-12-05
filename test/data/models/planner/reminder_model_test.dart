import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/data/models/planner/reminder_model.dart';

import '../../../helpers/planner_helper.dart';

void main() {
  group('ReminderModel', () {
    ReminderModel givenReminder({required int offset, required int offsetType}) => ReminderModel.fromJson(
          givenReminderJson(startOfRange: '2026-11-23T14:45:00Z', offset: offset, offsetType: offsetType),
        );

    test('test_occurrence_start_adds_the_offset_back_to_the_start_of_range', () {
      // THEN
      expect(givenReminder(offset: 15, offsetType: 0).occurrenceStart, DateTime.utc(2026, 11, 23, 15));
      expect(givenReminder(offset: 2, offsetType: 1).occurrenceStart, DateTime.utc(2026, 11, 23, 16, 45));
      expect(givenReminder(offset: 2, offsetType: 2).occurrenceStart, DateTime.utc(2026, 11, 25, 14, 45));
      expect(givenReminder(offset: 1, offsetType: 3).occurrenceStart, DateTime.utc(2026, 11, 30, 14, 45));
    });
  });
}
