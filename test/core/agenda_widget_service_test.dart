import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/config/app_route.dart';
import 'package:heliumapp/core/agenda_widget_service.dart';
import 'package:heliumapp/data/models/planner/homework_model.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import '../helpers/planner_helper.dart';
import '../mocks/mock_models.dart';

void main() {
  tz_data.initializeTimeZones();

  final now = DateTime.utc(2026, 11, 18, 12);

  HomeworkModel givenHomework(
    int id,
    String start, {
    bool allDay = false,
    String? rule,
    int category = 1,
    bool completed = false,
  }) {
    final end = DateTime.parse(start).add(const Duration(hours: 1)).toUtc().toIso8601String();
    return HomeworkModel.fromJson(
      givenHomeworkJson(
        id: id,
        title: 'Homework $id',
        start: start,
        end: end,
        allDay: allDay,
        recurrenceRule: rule,
        category: category,
        completed: completed,
      ),
    );
  }

  Map<String, dynamic> buildAt({
    List<HomeworkModel> homeworks = const [],
    bool colorByCategory = false,
    String timeZone = 'Europe/Amsterdam',
  }) {
    return AgendaWidgetService.buildSnapshot(
      homeworks: homeworks,
      courses: [MockModels.createCourse(id: 1, title: 'Calculus', color: const Color(0xFF4986E7))],
      categories: [MockModels.createCategory(id: 1, color: const Color(0xFFE21D55))],
      settings: MockModels.createUserSettings(
        timeZone: timeZone,
        eventsColor: const Color(0xFF4CAF50),
        colorByCategory: colorByCategory,
      ),
      now: now,
      overdueFrom: DateTime.utc(2026, 9, 1),
    );
  }

  List<Map<String, dynamic>> itemsOf(Map<String, dynamic> snapshot) =>
      (snapshot['items'] as List).cast<Map<String, dynamic>>();

  group('AgendaWidgetService.buildSnapshot', () {
    test('describes a signed-in snapshot in the user zone', () {
      // WHEN
      final snapshot = buildAt(homeworks: [givenHomework(1, '2026-11-20T15:00:00Z')]);

      // THEN
      expect(snapshot['version'], 1);
      expect(snapshot['signedIn'], isTrue);
      expect(snapshot['timeZone'], 'Europe/Amsterdam');
      expect(snapshot['generatedAt'], '2026-11-18T12:00:00.000Z');
    });

    test('writes an assignment with its class, color, labels and deep link', () {
      // WHEN
      final item = itemsOf(buildAt(homeworks: [givenHomework(12, '2026-11-20T15:00:00Z')])).single;

      // THEN
      expect(item['key'], 'homework:12');
      expect(item['courseGroupId'], 1);
      expect(item['courseId'], 1);
      expect(item['className'], 'Calculus');
      expect(item['color'], '#4986e7');
      expect(item['day'], '2026-11-20');
      expect(item['timeLabel'], '4 PM', reason: '15:00 UTC is 4 PM in Amsterdam');
      expect(item['repeating'], isFalse);
      expect(item['url'], 'heliumwidget://open/planner/assignment/12/details');
    });

    test('uses the category color when the user colors by category', () {
      // WHEN
      final item = itemsOf(
        buildAt(homeworks: [givenHomework(12, '2026-11-20T15:00:00Z')], colorByCategory: true),
      ).single;

      // THEN
      expect(item['color'], '#e21d55');
    });

    test('labels an all-day assignment and days beyond the week', () {
      // WHEN
      final items = itemsOf(
        buildAt(
          homeworks: [givenHomework(1, '2026-11-18T23:00:00Z', allDay: true), givenHomework(2, '2026-11-25T15:00:00Z')],
        ),
      );

      // THEN
      expect(items[0]['timeLabel'], 'All day');
      expect(items[0]['day'], '2026-11-19', reason: 'midnight Nov 19 in Amsterdam');
      expect(items[1]['day'], '2026-11-25');
    });

    test('names every day the widgets may label, in the app\'s formats', () {
      // WHEN
      final days = buildAt(homeworks: [givenHomework(1, '2026-10-01T08:00:00Z')])['days'] as Map<String, dynamic>;

      // THEN
      expect(days.keys.first, '2026-10-01', reason: 'the oldest overdue day, however long ago');
      expect(days.length, 63, reason: 'every day from Oct 1 through Dec 2');
      expect(days.keys.last, '2026-12-02', reason: 'two weeks out, so a stale snapshot still names today');
      expect(days['2026-11-18'], {'weekday': 'Wednesday', 'date': 'Wed, Nov 18'});
      expect(days['2026-11-20'], {'weekday': 'Friday', 'date': 'Fri, Nov 20'});
    });

    for (final (timeZone, firstDay) in [('Europe/Amsterdam', '2026-10-01'), ('America/Los_Angeles', '2026-09-30')]) {
      test('test_names_days_from_the_oldest_overdue_day_in_$timeZone', () {
        // WHEN
        final days =
            buildAt(homeworks: [givenHomework(1, '2026-09-30T23:30:00Z')], timeZone: timeZone)['days']
                as Map<String, dynamic>;

        // THEN
        expect(days.keys.first, firstDay, reason: '11:30 PM UTC on Sep 30 is that day in $timeZone');
      });
    }

    test('keys each repeating occurrence by its start', () {
      // WHEN
      final items = itemsOf(
        buildAt(homeworks: [givenHomework(3, '2026-11-16T15:00:00Z', rule: 'FREQ=WEEKLY;BYDAY=MO')]),
      );

      // THEN
      expect(items.map((item) => item['key']), [
        'homework:3:2026-11-16T15:00:00.000Z',
        'homework:3:2026-11-23T15:00:00.000Z',
      ], reason: 'Nov 30 is past the next 7 days');
      expect(items.every((item) => item['repeating'] == true), isTrue);
    });

    test('test_links_each_repeating_occurrence_to_itself', () {
      // GIVEN
      final series = givenHomework(3, '2026-11-16T15:00:00Z', rule: 'FREQ=WEEKLY;BYDAY=MO');

      // WHEN
      final items = itemsOf(buildAt(homeworks: [series]));

      // THEN
      expect(items.map((item) => DeepLinkParam.occurrenceFrom(Uri.parse(item['url'] as String))), [
        DateTime.utc(2026, 11, 16, 15),
        DateTime.utc(2026, 11, 23, 15),
      ]);
    });

    test('keeps every overdue assignment, all of today and 20 more', () {
      // WHEN
      final snapshot = buildAt(
        homeworks: [
          for (var i = 0; i < 8; i++) givenHomework(i + 1, '2026-11-1${i + 1}T08:00:00Z'),
          for (var i = 8; i < 33; i++) givenHomework(i + 1, '2026-11-18T20:00:00Z'),
          for (var i = 33; i < 58; i++) givenHomework(i + 1, '2026-11-20T15:00:00Z'),
        ],
      );

      // THEN
      final items = itemsOf(snapshot);
      expect(
        items.where((item) => item['day'].compareTo('2026-11-18') < 0).map((item) => item['id']),
        [1, 2, 3, 4, 5, 6, 7],
        reason: 'every overdue in due order, for the widgets to refill as the student checks them off',
      );
      expect(
        items.where((item) => item['day'] == '2026-11-18').length,
        26,
        reason: 'everything due today stays, including Nov 18 at 9 AM',
      );
      expect(items.where((item) => item['day'] == '2026-11-20').length, 20);
      expect(snapshot['olderOverdueCount'], 0);
    });

    test('keeps work due earlier today under today, completed or not', () {
      // GIVEN
      final earlierToday = givenHomework(1, '2026-11-18T08:00:00Z');
      final completedEarlierToday = givenHomework(2, '2026-11-18T09:00:00Z', completed: true);
      final yesterday = givenHomework(3, '2026-11-17T22:00:00Z');

      // WHEN
      final snapshot = buildAt(homeworks: [earlierToday, completedEarlierToday, yesterday]);

      // THEN
      expect(
        itemsOf(snapshot).map((item) => (item['id'], item['day'])),
        [(3, '2026-11-17'), (1, '2026-11-18'), (2, '2026-11-18')],
        reason: '11 PM on Nov 17 in Amsterdam is overdue; 9 AM and 10 AM today are not',
      );
      expect(snapshot['olderOverdueCount'], 0);
    });

    test('names only today onward when nothing is overdue', () {
      // WHEN
      final days = buildAt()['days'] as Map<String, dynamic>;

      // THEN
      expect(days.keys.first, '2026-11-18');
    });
  });

  group('replaceOccurrenceInSnapshot', () {
    test('test_a_completed_occurrence_row_becomes_its_split_off_assignment', () {
      // GIVEN
      final snapshot = buildAt(homeworks: [givenHomework(3, '2026-11-16T15:00:00Z', rule: 'FREQ=WEEKLY;BYDAY=MO')]);
      final splitOff = givenHomework(9, '2026-11-16T15:00:00Z', completed: true);

      // WHEN
      replaceOccurrenceInSnapshot(snapshot, 'homework:3:2026-11-16T15:00:00.000Z', splitOff);

      // THEN
      final items = itemsOf(snapshot);
      expect(items.first['key'], 'homework:9');
      expect(items.first['id'], 9);
      expect(items.first['completed'], isTrue);
      expect(items.first['repeating'], isFalse, reason: 'so the row can be unchecked like any assignment');
      expect(items.first['url'], 'heliumwidget://open/planner/assignment/9/details');
      expect(items.last['key'], 'homework:3:2026-11-23T15:00:00.000Z', reason: 'the next occurrence stays');
    });
  });

  group('hasPendingCompletion', () {
    test('test_an_assignment_checked_off_on_the_widget_is_pending_until_its_save_settles', () {
      // GIVEN
      final stored = buildAt(homeworks: [givenHomework(1, '2026-11-19T15:00:00Z')]);
      itemsOf(stored).first
        ..['completed'] = true
        ..['completionPendingSince'] = now.subtract(const Duration(seconds: 1)).millisecondsSinceEpoch;

      // WHEN
      final pending = AgendaWidgetService.hasPendingCompletion(stored, now, homeworkId: 1);

      // THEN
      expect(pending, isTrue);
    });

    test('test_nothing_is_pending_once_the_save_settled', () {
      // GIVEN
      final stored = buildAt(homeworks: [givenHomework(1, '2026-11-19T15:00:00Z', completed: true)]);

      // WHEN
      final pending = AgendaWidgetService.hasPendingCompletion(stored, now);

      // THEN
      expect(pending, isFalse);
    });

    test('test_another_assignments_save_does_not_hold_this_one', () {
      // GIVEN
      final stored = buildAt(
        homeworks: [givenHomework(1, '2026-11-19T15:00:00Z'), givenHomework(2, '2026-11-20T15:00:00Z')],
      );
      itemsOf(stored).first
        ..['completed'] = true
        ..['completionPendingSince'] = now.millisecondsSinceEpoch;

      // WHEN
      final pendingForOther = AgendaWidgetService.hasPendingCompletion(stored, now, homeworkId: 2);
      final pendingForAny = AgendaWidgetService.hasPendingCompletion(stored, now);

      // THEN
      expect(pendingForOther, isFalse);
      expect(pendingForAny, isTrue);
    });

    test('test_a_save_that_never_settled_stops_counting_as_pending', () {
      // GIVEN
      final stored = buildAt(homeworks: [givenHomework(1, '2026-11-19T15:00:00Z')]);
      itemsOf(stored).first
        ..['completed'] = true
        ..['completionPendingSince'] = now.subtract(const Duration(minutes: 6)).millisecondsSinceEpoch;

      // WHEN
      final pending = AgendaWidgetService.hasPendingCompletion(stored, now, homeworkId: 1);

      // THEN
      expect(pending, isFalse);
    });

    test('test_nothing_is_pending_without_a_stored_snapshot', () {
      // WHEN
      final pending = AgendaWidgetService.hasPendingCompletion(null, now);

      // THEN
      expect(pending, isFalse);
    });
  });

  group('isAwaitingSave', () {
    test('test_a_tap_that_reaches_the_app_after_its_check_off_went_stale_is_not_saved', () {
      // GIVEN
      final item = itemsOf(buildAt(homeworks: [givenHomework(1, '2026-11-19T15:00:00Z', completed: true)])).first
        ..['completed'] = false
        ..['completionPendingSince'] = now.subtract(const Duration(hours: 2)).millisecondsSinceEpoch;

      // WHEN
      final awaitingSave = AgendaWidgetService.isAwaitingSave(item, now);

      // THEN
      expect(awaitingSave, isFalse);
    });
  });

  group('settleItem', () {
    test('test_a_finished_save_settles_its_own_tap', () {
      // GIVEN
      final tapPendingSince = now.millisecondsSinceEpoch;
      final item = itemsOf(buildAt(homeworks: [givenHomework(1, '2026-11-19T15:00:00Z')])).first
        ..['completed'] = true
        ..['completionPendingSince'] = tapPendingSince;

      // WHEN
      final settled = AgendaWidgetService.settleItem(item, tapPendingSince: tapPendingSince);

      // THEN
      expect(settled, isTrue);
      expect(item.containsKey('completionPendingSince'), isFalse);
      expect(item['completed'], isTrue);
    });

    test('test_a_save_finishing_after_a_newer_tap_leaves_the_row_to_that_tap', () {
      // GIVEN
      final firstTap = now.millisecondsSinceEpoch;
      final secondTap = now.add(const Duration(seconds: 1)).millisecondsSinceEpoch;
      final item = itemsOf(buildAt(homeworks: [givenHomework(1, '2026-11-19T15:00:00Z')])).first
        ..['completed'] = false
        ..['completionPendingSince'] = secondTap;

      // WHEN
      final settled = AgendaWidgetService.settleItem(item, tapPendingSince: firstTap, completed: true);

      // THEN
      expect(settled, isFalse);
      expect(item['completionPendingSince'], secondTap, reason: 'the second tap still has to save');
      expect(item['completed'], isFalse);
      expect(AgendaWidgetService.isAwaitingSave(item, now), isTrue);
    });

    test('test_a_failed_save_puts_the_box_back', () {
      // GIVEN
      final tapPendingSince = now.millisecondsSinceEpoch;
      final item = itemsOf(buildAt(homeworks: [givenHomework(1, '2026-11-19T15:00:00Z')])).first
        ..['completed'] = true
        ..['completionPendingSince'] = tapPendingSince;

      // WHEN
      AgendaWidgetService.settleItem(item, tapPendingSince: tapPendingSince, completed: false);

      // THEN
      expect(item['completed'], isFalse);
      expect(item.containsKey('completionPendingSince'), isFalse);
    });
  });

  group('keepPendingCompletions', () {
    test('test_a_refresh_keeps_a_check_off_the_widget_is_still_saving', () {
      // GIVEN
      final stored = buildAt(homeworks: [givenHomework(1, '2026-11-19T15:00:00Z')]);
      itemsOf(stored).first
        ..['completed'] = true
        ..['completionPendingSince'] = now.subtract(const Duration(seconds: 1)).millisecondsSinceEpoch;
      final refreshed = buildAt(homeworks: [givenHomework(1, '2026-11-19T15:00:00Z')]);

      // WHEN
      AgendaWidgetService.keepPendingCompletions(refreshed, stored, now);

      // THEN
      expect(itemsOf(refreshed).first['completed'], isTrue, reason: 'fetched before the save landed');
      expect(itemsOf(refreshed).first['completionPendingSince'], isNotNull, reason: 'still pending until it settles');
    });

    test('test_a_refresh_keeps_a_pending_uncheck', () {
      // GIVEN
      final stored = buildAt(homeworks: [givenHomework(1, '2026-11-19T15:00:00Z', completed: true)]);
      itemsOf(stored).first
        ..['completed'] = false
        ..['completionPendingSince'] = now.millisecondsSinceEpoch;
      final refreshed = buildAt(homeworks: [givenHomework(1, '2026-11-19T15:00:00Z', completed: true)]);

      // WHEN
      AgendaWidgetService.keepPendingCompletions(refreshed, stored, now);

      // THEN
      expect(itemsOf(refreshed).first['completed'], isFalse);
    });

    test('test_a_refresh_takes_the_fetched_state_once_the_check_off_settled', () {
      // GIVEN
      final stored = buildAt(homeworks: [givenHomework(1, '2026-11-19T15:00:00Z')]);
      itemsOf(stored).first['completed'] = true;
      final refreshed = buildAt(homeworks: [givenHomework(1, '2026-11-19T15:00:00Z')]);

      // WHEN
      AgendaWidgetService.keepPendingCompletions(refreshed, stored, now);

      // THEN
      expect(itemsOf(refreshed).first['completed'], isFalse);
    });

    test('test_a_check_off_whose_save_never_settled_stops_counting', () {
      // GIVEN
      final stored = buildAt(homeworks: [givenHomework(1, '2026-11-19T15:00:00Z')]);
      itemsOf(stored).first
        ..['completed'] = true
        ..['completionPendingSince'] = now.subtract(const Duration(minutes: 6)).millisecondsSinceEpoch;
      final refreshed = buildAt(homeworks: [givenHomework(1, '2026-11-19T15:00:00Z')]);

      // WHEN
      AgendaWidgetService.keepPendingCompletions(refreshed, stored, now);

      // THEN
      expect(itemsOf(refreshed).first['completed'], isFalse);
      expect(itemsOf(refreshed).first.containsKey('completionPendingSince'), isFalse);
    });

    test('test_a_refresh_leaves_other_items_as_fetched', () {
      // GIVEN
      final stored = buildAt(
        homeworks: [givenHomework(1, '2026-11-19T15:00:00Z'), givenHomework(2, '2026-11-20T15:00:00Z')],
      );
      itemsOf(stored).first
        ..['completed'] = true
        ..['completionPendingSince'] = now.millisecondsSinceEpoch;
      final refreshed = buildAt(
        homeworks: [
          givenHomework(1, '2026-11-19T15:00:00Z'),
          givenHomework(2, '2026-11-20T15:00:00Z', completed: true),
        ],
      );

      // WHEN
      AgendaWidgetService.keepPendingCompletions(refreshed, stored, now);

      // THEN
      expect(itemsOf(refreshed).last['completed'], isTrue);
      expect(itemsOf(refreshed).last.containsKey('completionPendingSince'), isFalse);
    });
  });
}
