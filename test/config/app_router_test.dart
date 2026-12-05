import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/config/app_route.dart';
import 'package:heliumapp/config/app_router.dart';

void main() {
  group('Platform deep links', () {
    test('test_assignment_link_matches_platform_deeplinkutils', () {
      // WHEN
      final route = reminderEntityRoute(homeworkId: 1);

      // THEN
      expect(route, '/planner/assignment/1/details');
    });

    test('test_event_link_matches_platform_deeplinkutils', () {
      // WHEN
      final route = reminderEntityRoute(eventId: 1);

      // THEN
      expect(route, '/planner/event/1/details');
    });

    test('test_attachments_steps_match_platform_deeplinkutils', () {
      // THEN
      expect(plannerItemDialogSteps, contains('attachments'));
    });

    test('test_class_link_matches_platform_deeplinkutils', () {
      // WHEN
      final route = reminderEntityRoute(courseId: 1);

      // THEN
      expect(route, '/classes/1/details');
    });

    test('test_class_schedule_link_matches_platform_deeplinkutils', () {
      // THEN
      expect(courseDialogSteps, contains('schedule'));
    });

    test('test_occurrence_link_matches_platform_deeplinkutils', () {
      // GIVEN
      final occurrenceStart = DateTime.utc(2026, 11, 23, 15);

      // WHEN
      final route = Uri.parse(reminderEntityRoute(homeworkId: 1, occurrenceStart: occurrenceStart)!);

      // THEN
      expect(route.path, '/planner/assignment/1/details');
      expect(DeepLinkParam.occurrenceFrom(route), occurrenceStart);
      final platformLink = Uri.parse('/planner/assignment/1/details?occurrence=2026-11-23T15%3A00%3A00Z');
      expect(DeepLinkParam.occurrenceFrom(platformLink), occurrenceStart, reason: 'the form platform links use');
    });

    test('test_link_without_an_occurrence_names_none', () {
      // THEN
      expect(reminderEntityRoute(homeworkId: 1), '/planner/assignment/1/details');
      expect(DeepLinkParam.occurrenceFrom(Uri.parse('/planner/assignment/1/details')), isNull);
    });
  });
}
