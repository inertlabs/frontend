import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/data/models/planner/course_schedule_model.dart';
import 'package:heliumapp/presentation/features/courses/constants/schedule_constants.dart';

import '../../../../helpers/planner_helper.dart';

CourseScheduleModel _schedule(Map<String, dynamic> rotation) =>
    CourseScheduleModel.fromJson({...givenCourseScheduleJson(), 'anchor_date': '2026-09-01', ...rotation});

void main() {
  group('ScheduleTemplate.labelFor', () {
    test('test_known_template_reads_as_its_preset', () {
      // GIVEN
      final schedule = _schedule({'template': ScheduleTemplate.sixDayCycle, 'cycle_length': 6});

      // WHEN
      final label = ScheduleTemplate.labelFor(schedule);

      // THEN
      expect(label, '6-Day Cycle');
    });

    test('test_unknown_template_reads_as_its_cycle_length', () {
      // GIVEN
      final schedule = _schedule({'template': 99, 'cycle_length': 3});

      // WHEN
      final label = ScheduleTemplate.labelFor(schedule);

      // THEN
      expect(label, '3-Day Cycle', reason: 'The cycle length the platform sends is the truth, whatever its template');
    });

    test('test_weekly_schedule_has_no_label', () {
      // GIVEN
      final schedule = _schedule({});

      // WHEN
      final label = ScheduleTemplate.labelFor(schedule);

      // THEN
      expect(label, isNull);
    });
  });
}
