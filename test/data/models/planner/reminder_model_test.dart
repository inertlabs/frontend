import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/data/models/planner/reminder_model.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/standalone.dart' as tz;

import '../../../helpers/planner_helper.dart';

void main() {
  tz_data.initializeTimeZones();

  final amsterdam = tz.getLocation('Europe/Amsterdam');
  final losAngeles = tz.getLocation('America/Los_Angeles');

  group('ReminderModel', () {
    ReminderModel givenReminder({required int offset, required int offsetType}) => ReminderModel.fromJson(
      givenReminderJson(startOfRange: '2026-11-23T14:45:00Z', offset: offset, offsetType: offsetType),
    );

    test('test_occurrence_start_adds_the_offset_back_to_the_start_of_range', () {
      // THEN
      expect(givenReminder(offset: 15, offsetType: 0).occurrenceStartIn(losAngeles), DateTime.utc(2026, 11, 23, 15));
      expect(givenReminder(offset: 2, offsetType: 1).occurrenceStartIn(losAngeles), DateTime.utc(2026, 11, 23, 16, 45));
      expect(givenReminder(offset: 2, offsetType: 2).occurrenceStartIn(losAngeles), DateTime.utc(2026, 11, 25, 14, 45));
      expect(givenReminder(offset: 1, offsetType: 3).occurrenceStartIn(losAngeles), DateTime.utc(2026, 11, 30, 14, 45));
    });

    test('test_occurrence_start_keeps_the_local_time_of_a_day_or_week_offset_across_dst', () {
      // GIVEN
      final dayBeforeSpringForward = ReminderModel.fromJson(
        givenReminderJson(startOfRange: '2026-03-07T18:00:00Z', offset: 1, offsetType: 2),
      );
      final weekBeforeFallBack = ReminderModel.fromJson(
        givenReminderJson(startOfRange: '2026-10-29T17:00:00Z', offset: 1, offsetType: 3),
      );
      final dayBeforeAmsterdamSpringForward = ReminderModel.fromJson(
        givenReminderJson(startOfRange: '2026-03-28T09:00:00Z', offset: 1, offsetType: 2),
      );

      // THEN
      expect(
        dayBeforeSpringForward.occurrenceStartIn(losAngeles),
        DateTime.utc(2026, 3, 8, 17),
        reason: '10 AM Mar 7 is a day before 10 AM Mar 8, which is on summer time',
      );
      expect(
        weekBeforeFallBack.occurrenceStartIn(losAngeles),
        DateTime.utc(2026, 11, 5, 18),
        reason: '10 AM Oct 29 is a week before 10 AM Nov 5, which is on winter time',
      );
      expect(
        dayBeforeAmsterdamSpringForward.occurrenceStartIn(amsterdam),
        DateTime.utc(2026, 3, 29, 8),
        reason: '10 AM Mar 28 is a day before 10 AM Mar 29, which is on summer time',
      );
    });

    test('test_occurrence_start_of_a_day_offset_ignores_the_device_time_zone', () {
      // GIVEN
      final dayBeforeTwoThirty = ReminderModel.fromJson(
        givenReminderJson(startOfRange: '2026-03-07T01:30:00Z', offset: 1, offsetType: 2),
      );

      // THEN
      expect(
        dayBeforeTwoThirty.occurrenceStartIn(amsterdam),
        DateTime.utc(2026, 3, 8, 1, 30),
        reason:
            "2:30 AM Mar 8 exists in Amsterdam, though a US device's clocks skip it (run with TZ=America/Los_Angeles)",
      );
    });

    test('test_occurrence_start_keeps_elapsed_time_for_a_minute_or_hour_offset_across_dst', () {
      // GIVEN
      final hoursAcrossSpringForward = ReminderModel.fromJson(
        givenReminderJson(startOfRange: '2026-03-08T09:00:00Z', offset: 3, offsetType: 1),
      );

      // THEN
      expect(hoursAcrossSpringForward.occurrenceStartIn(losAngeles), DateTime.utc(2026, 3, 8, 12));
    });

    test('test_occurrence_start_is_unknown_for_an_offset_type_this_app_version_does_not_know', () {
      // GIVEN
      final reminder = givenReminder(offset: 2, offsetType: 99);

      // THEN
      expect(reminder.occurrenceStartIn(losAngeles), isNull, reason: 'never a guessed occurrence time');
    });
  });
}
