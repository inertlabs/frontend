import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/data/models/planner/homework_model.dart';
import 'package:heliumapp/data/models/planner/reminder_model.dart';
import 'package:heliumapp/utils/date_time_helpers.dart';
import 'package:heliumapp/utils/planner_helper.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/standalone.dart' as tz;

import '../helpers/planner_helper.dart';

void main() {
  tz_data.initializeTimeZones();

  final amsterdam = tz.getLocation('Europe/Amsterdam');
  final losAngeles = tz.getLocation('America/Los_Angeles');

  HomeworkModel givenHomework(
    int id,
    String start, {
    String? end,
    bool allDay = false,
    bool showEndTime = true,
    bool completed = false,
    int course = 1,
    String? rule,
    List<String>? exceptions,
  }) {
    return HomeworkModel.fromJson(
      givenHomeworkJson(
        id: id,
        title: 'Homework $id',
        start: start,
        end: end ?? DateTime.parse(start).add(const Duration(hours: 1)).toUtc().toIso8601String(),
        allDay: allDay,
        showEndTime: showEndTime,
        completed: completed,
        course: course,
        recurrenceRule: rule,
        exceptionDates: exceptions,
      ),
    );
  }

  ({List<dynamic> items, int olderOverdueCount}) agendaAt(
    DateTime now, {
    List<HomeworkModel> homeworks = const [],
    tz.Location? timeZone,
    DateTime? olderOverdueFrom,
  }) {
    final agenda = PlannerHelper.agendaItems(
      homeworks: homeworks,
      timeZone: timeZone ?? amsterdam,
      now: now,
      olderOverdueFrom: olderOverdueFrom ?? DateTime.utc(2026, 9, 1),
      daysBack: 14,
      daysAhead: 14,
    );
    return (items: agenda.items, olderOverdueCount: agenda.olderOverdueCount);
  }

  group('PlannerHelper.isOverdue', () {
    for (final timeZone in [amsterdam, losAngeles]) {
      test(
        'is overdue once due, at its end when it shows one, and all-day once its last day ends, in ${timeZone.name}',
        () {
          // GIVEN
          final now = tz.TZDateTime(timeZone, 2026, 11, 18, 16);

          // WHEN
          bool overdue(
            DateTime start,
            DateTime end, {
            bool allDay = false,
            bool showEndTime = false,
            bool completed = false,
          }) => PlannerHelper.isOverdue(
            completed: completed,
            start: start,
            end: end,
            allDay: allDay,
            showEndTime: showEndTime,
            now: now,
            timeZone: timeZone,
          );

          // THEN
          final earlierToday = tz.TZDateTime(timeZone, 2026, 11, 18, 14);
          final laterToday = tz.TZDateTime(timeZone, 2026, 11, 18, 20);
          final yesterday = tz.TZDateTime(timeZone, 2026, 11, 17);
          final today = tz.TZDateTime(timeZone, 2026, 11, 18);
          final tomorrow = tz.TZDateTime(timeZone, 2026, 11, 19);
          expect(overdue(earlierToday, earlierToday), isTrue, reason: 'due earlier today');
          expect(overdue(earlierToday, earlierToday, completed: true), isFalse);
          expect(overdue(laterToday, laterToday), isFalse, reason: 'due later today');
          expect(overdue(earlierToday, laterToday, showEndTime: true), isFalse, reason: 'ends later today');
          expect(overdue(earlierToday, laterToday), isTrue, reason: 'a hidden end is not its due time');
          expect(
            overdue(earlierToday, tz.TZDateTime(timeZone, 2026, 11, 18, 15), showEndTime: true),
            isTrue,
            reason: 'ended earlier today',
          );
          expect(overdue(yesterday, today, allDay: true), isTrue, reason: 'all-day yesterday');
          expect(overdue(yesterday, yesterday, allDay: true), isTrue, reason: 'all-day yesterday with no length');
          expect(overdue(today, tomorrow, allDay: true), isFalse, reason: 'all-day today is due by midnight');
          expect(overdue(yesterday, tomorrow, allDay: true), isFalse, reason: 'all-day through today');
        },
      );
    }
  });

  group('PlannerHelper.isOverdueByDay', () {
    for (final timeZone in [amsterdam, losAngeles]) {
      test('is overdue only when due before today in ${timeZone.name}', () {
        // GIVEN
        final now = tz.TZDateTime(timeZone, 2026, 11, 18, 12);
        final today = HeliumDateTime.midnightIn(now, timeZone);

        // WHEN
        bool overdue(DateTime start, {bool completed = false}) =>
            PlannerHelper.isOverdueByDay(completed: completed, start: start, today: today);

        // THEN
        expect(overdue(tz.TZDateTime(timeZone, 2026, 11, 18, 9)), isFalse, reason: 'due earlier today');
        expect(overdue(tz.TZDateTime(timeZone, 2026, 11, 18)), isFalse, reason: 'all-day today');
        expect(overdue(tz.TZDateTime(timeZone, 2026, 11, 17, 23, 59)), isTrue, reason: 'due late yesterday');
        expect(overdue(tz.TZDateTime(timeZone, 2026, 11, 17, 23, 59), completed: true), isFalse);
      });
    }
  });

  group('PlannerHelper.lastOverdueOccurrence', () {
    late HomeworkModel series;

    setUp(() {
      series = givenHomework(
        1,
        '2026-11-02T15:00:00Z',
        showEndTime: false,
        rule: 'FREQ=WEEKLY;BYDAY=MO',
        exceptions: ['2026-11-16T15:00:00Z'],
      );
    });

    test("is today's occurrence once it is due", () {
      // WHEN
      final last = PlannerHelper.lastOverdueOccurrence(series, tz.TZDateTime(amsterdam, 2026, 11, 23, 17), amsterdam);

      // THEN
      expect(last.toString(), '2026-11-23 16:00:00.000+0100');
    });

    test('skips exceptions and occurrences not yet due', () {
      // WHEN
      final last = PlannerHelper.lastOverdueOccurrence(series, tz.TZDateTime(amsterdam, 2026, 11, 23, 15), amsterdam);

      // THEN
      expect(
        last.toString(),
        '2026-11-09 16:00:00.000+0100',
        reason: "Nov 16 is an exception and Nov 23's is due at 4 PM",
      );
    });

    test('is decided by the end of each occurrence when the series shows one', () {
      // GIVEN
      final withEnd = givenHomework(
        3,
        '2026-11-02T15:00:00Z',
        end: '2026-11-02T16:30:00Z',
        showEndTime: true,
        rule: 'FREQ=WEEKLY;BYDAY=MO',
      );

      // WHEN
      final last = PlannerHelper.lastOverdueOccurrence(withEnd, tz.TZDateTime(amsterdam, 2026, 11, 23, 17), amsterdam);

      // THEN
      expect(last.toString(), '2026-11-16 16:00:00.000+0100', reason: "Nov 23's ends at 5:30 PM");
    });

    test('leaves out an all-day occurrence until its day ends', () {
      // GIVEN
      final allDay = givenHomework(
        2,
        '2026-11-20T23:00:00Z',
        end: '2026-11-21T23:00:00Z',
        allDay: true,
        rule: 'FREQ=DAILY',
      );

      // WHEN
      final last = PlannerHelper.lastOverdueOccurrence(allDay, tz.TZDateTime(amsterdam, 2026, 11, 23, 22), amsterdam);

      // THEN
      expect(last.toString(), '2026-11-22 00:00:00.000+0100');
    });

    test("is today's occurrence when the device's date is still yesterday", () {
      // GIVEN
      final daily = givenHomework(4, '2026-12-03T23:18:00Z', showEndTime: false, rule: 'FREQ=DAILY;COUNT=7');

      // WHEN
      final last = PlannerHelper.lastOverdueOccurrence(daily, DateTime.utc(2026, 12, 6, 23, 19), amsterdam);

      // THEN
      expect(
        last.toString(),
        '2026-12-07 00:18:00.000+0100',
        reason: "Dec 7's 12:18 AM is a minute overdue in Amsterdam while UTC is still Dec 6",
      );
    });

    test('is not yet the occurrence that ends this very minute', () {
      // GIVEN
      final daily = givenHomework(
        5,
        '2026-12-01T14:00:00Z',
        end: '2026-12-01T15:00:00Z',
        showEndTime: true,
        rule: 'FREQ=DAILY',
      );

      // WHEN
      final atEnd = PlannerHelper.lastOverdueOccurrence(daily, tz.TZDateTime(amsterdam, 2026, 12, 7, 16), amsterdam);
      final aMinuteLater = PlannerHelper.lastOverdueOccurrence(
        daily,
        tz.TZDateTime(amsterdam, 2026, 12, 7, 16, 1),
        amsterdam,
      );

      // THEN
      expect(atEnd.toString(), '2026-12-06 15:00:00.000+0100', reason: "Dec 7's is due when it ends at 4 PM");
      expect(aMinuteLater.toString(), '2026-12-07 15:00:00.000+0100');
    });

    test('keeps the last occurrence when its UTC UNTIL is still the day before in UTC', () {
      // GIVEN
      final daily = givenHomework(
        6,
        '2026-12-03T23:30:00Z',
        showEndTime: false,
        rule: 'FREQ=DAILY;UNTIL=20261209T233000Z',
      );

      // WHEN
      final last = PlannerHelper.lastOverdueOccurrence(daily, DateTime.utc(2026, 12, 15), amsterdam);

      // THEN
      expect(
        last.toString(),
        '2026-12-10 00:30:00.000+0100',
        reason: 'the series ends with its Dec 10 12:30 AM occurrence, which is Dec 9 in UTC',
      );
    });

    test('is null for a series not yet due', () {
      // WHEN
      final last = PlannerHelper.lastOverdueOccurrence(series, tz.TZDateTime(amsterdam, 2026, 11, 2, 15), amsterdam);

      // THEN
      expect(last, isNull);
    });
  });

  group('PlannerHelper.nextDueOccurrence', () {
    for (final (timeZone, firstDay, expected, reason) in [
      (amsterdam, '2030-05-05T22:00:00Z', '2030-05-20 00:00:00.000+0200', 'May 13 has ended in Amsterdam'),
      (losAngeles, '2030-05-06T07:00:00Z', '2030-05-13 00:00:00.000-0700', 'May 13 is still today in Los Angeles'),
    ]) {
      test('test_is_the_first_occurrence_not_yet_overdue_in_${timeZone.name}', () {
        // GIVEN
        final series = givenHomework(
          1,
          firstDay,
          end: DateTime.parse(firstDay).add(const Duration(days: 1)).toIso8601String(),
          allDay: true,
          rule: 'FREQ=WEEKLY;BYDAY=MO;COUNT=4',
        );

        // WHEN
        final next = PlannerHelper.nextDueOccurrence(series, DateTime.utc(2030, 5, 13, 23), timeZone);

        // THEN
        expect(next.toString(), expected, reason: reason);
      });
    }

    test('test_skips_an_exception', () {
      // GIVEN
      final series = givenHomework(
        1,
        '2030-05-06T15:00:00Z',
        rule: 'FREQ=WEEKLY;BYDAY=MO;COUNT=4',
        exceptions: ['2030-05-13T15:00:00Z'],
      );

      // WHEN
      final next = PlannerHelper.nextDueOccurrence(series, DateTime.utc(2030, 5, 8, 12), amsterdam);

      // THEN
      expect(next!.isAtSameMomentAs(DateTime.utc(2030, 5, 20, 15)), isTrue);
    });

    test('test_is_the_first_occurrence_when_it_starts_on_a_later_day_in_utc', () {
      // GIVEN
      final series = givenHomework(1, '2026-12-11T02:00:00Z', rule: 'FREQ=DAILY;COUNT=3');

      // WHEN
      final next = PlannerHelper.nextDueOccurrence(series, DateTime.utc(2026, 12, 6, 20), losAngeles);

      // THEN
      expect(next.toString(), '2026-12-10 18:00:00.000-0800', reason: 'the first occurrence is Dec 11 in UTC');
    });

    test('test_is_the_last_occurrence_once_every_occurrence_is_overdue', () {
      // GIVEN
      final series = givenHomework(1, '2017-05-08T16:00:00Z', rule: 'FREQ=WEEKLY;BYDAY=MO;COUNT=4');

      // WHEN
      final next = PlannerHelper.nextDueOccurrence(series, DateTime.utc(2026, 12, 5), losAngeles);

      // THEN
      expect(next!.isAtSameMomentAs(DateTime.utc(2017, 5, 29, 16)), isTrue);
    });
  });

  group('PlannerHelper.agendaItems', () {
    test('keeps assignments in the window and counts older incomplete ones', () {
      // GIVEN
      final now = DateTime.utc(2026, 11, 18, 12);
      final homeworks = [
        givenHomework(1, '2026-11-10T16:00:00Z'),
        givenHomework(2, '2026-11-10T16:00:00Z', completed: true),
        givenHomework(3, '2026-10-01T16:00:00Z'),
        givenHomework(4, '2026-11-25T16:00:00Z'),
        givenHomework(5, '2026-12-05T16:00:00Z'),
      ];

      // WHEN
      final agenda = agendaAt(now, homeworks: homeworks);

      // THEN
      expect(
        agenda.items.map((item) => item.id),
        [1, 4],
        reason: 'completed once due, older than 14 days and later than 14 days ahead are left out',
      );
      expect(agenda.olderOverdueCount, 1);
    });

    test('keeps completed assignments through the day they are due', () {
      // GIVEN
      final now = DateTime.utc(2026, 11, 18, 12);
      final homeworks = [
        givenHomework(1, '2026-11-18T08:00:00Z', completed: true),
        givenHomework(2, '2026-11-20T16:00:00Z', completed: true),
        givenHomework(3, '2026-11-17T16:00:00Z', completed: true),
        givenHomework(4, '2026-11-18T16:00:00Z', completed: true),
      ];

      // WHEN
      final agenda = agendaAt(now, homeworks: homeworks);

      // THEN
      expect(
        agenda.items.map((item) => item.id),
        [1, 4, 2],
        reason: 'a completed assignment due earlier today stays until midnight; one due yesterday is dropped',
      );
    });

    test('measures the window in the user zone', () {
      // GIVEN
      final now = DateTime.utc(2026, 11, 17, 23, 30);
      final homeworks = [givenHomework(1, '2026-11-03T22:30:00Z')];

      // WHEN
      final inAmsterdam = agendaAt(now, homeworks: homeworks);
      final inLosAngeles = agendaAt(now, homeworks: homeworks, timeZone: losAngeles);

      // THEN
      expect(inAmsterdam.items, isEmpty, reason: 'it is Nov 18 in Amsterdam, so the window starts Nov 4');
      expect(inAmsterdam.olderOverdueCount, 1);
      expect(inLosAngeles.items.map((item) => item.id), [1], reason: 'it is Nov 17 in Los Angeles');
    });

    test('expands a repeating assignment and skips its exceptions', () {
      // GIVEN
      final now = DateTime.utc(2026, 11, 18, 12);
      final series = givenHomework(
        1,
        '2026-11-02T15:00:00Z',
        rule: 'FREQ=WEEKLY;BYDAY=MO',
        exceptions: ['2026-11-16T15:00:00Z'],
      );

      // WHEN
      final agenda = agendaAt(now, homeworks: [series]);

      // THEN
      expect(agenda.items.map((item) => tz.TZDateTime.from(item.start, amsterdam).toString()), [
        '2026-11-09 16:00:00.000+0100',
        '2026-11-23 16:00:00.000+0100',
        '2026-11-30 16:00:00.000+0100',
      ]);
      expect(agenda.olderOverdueCount, 1, reason: 'the Nov 2 occurrence is before the window, which starts Nov 4');
    });

    test("counts a repeating assignment's occurrences before the window from where loading starts", () {
      // GIVEN
      final now = DateTime.utc(2026, 11, 18, 12);
      final series = givenHomework(
        1,
        '2026-10-05T14:00:00Z',
        rule: 'FREQ=WEEKLY;BYDAY=MO',
        exceptions: ['2026-10-19T14:00:00Z'],
      );

      // WHEN
      final agenda = agendaAt(now, homeworks: [series], olderOverdueFrom: DateTime.utc(2026, 10, 10));

      // THEN
      expect(
        agenda.olderOverdueCount,
        3,
        reason: 'Oct 12, Oct 26 and Nov 2; Oct 5 is before loading starts and Oct 19 is an exception',
      );
    });

    test('keeps a repeating assignment at the same wall clock across a DST change', () {
      // GIVEN
      final now = DateTime.utc(2026, 10, 20, 12);
      final series = givenHomework(1, '2026-10-19T14:00:00Z', rule: 'FREQ=WEEKLY;BYDAY=MO');

      // WHEN
      final agenda = agendaAt(now, homeworks: [series]);

      // THEN
      expect(agenda.items.map((item) => tz.TZDateTime.from(item.start, amsterdam).hour), everyElement(16));
      expect(agenda.items.length, 3);
    });

    test('ends each all-day occurrence at the next midnight across a DST change', () {
      // GIVEN
      final now = DateTime.utc(2026, 10, 20, 12);
      final inAmsterdam = givenHomework(
        1,
        '2026-10-17T22:00:00Z',
        end: '2026-10-18T22:00:00Z',
        allDay: true,
        rule: 'FREQ=WEEKLY;BYDAY=SU',
      );
      final inLosAngeles = givenHomework(
        1,
        '2026-10-18T07:00:00Z',
        end: '2026-10-19T07:00:00Z',
        allDay: true,
        rule: 'FREQ=WEEKLY;BYDAY=SU',
      );

      // WHEN
      final amsterdamAgenda = agendaAt(now, homeworks: [inAmsterdam]);
      final losAngelesAgenda = agendaAt(now, homeworks: [inLosAngeles], timeZone: losAngeles);

      // THEN
      final onDstDay = amsterdamAgenda.items.firstWhere((item) => tz.TZDateTime.from(item.start, amsterdam).day == 25);
      expect(
        tz.TZDateTime.from(onDstDay.end, amsterdam).toString(),
        '2026-10-26 00:00:00.000+0100',
        reason: 'Oct 25 is 25 hours long when the clocks go back, and its occurrence still ends at midnight',
      );
      expect(losAngelesAgenda.items.map((item) => tz.TZDateTime.from(item.end, losAngeles).hour), everyElement(0));
    });

    test('takes an occurrence at the start of the window and leaves one at its end', () {
      // GIVEN
      final now = DateTime.utc(2026, 11, 18, 12);
      final atStart = givenHomework(1, '2026-11-03T23:00:00Z');
      final atEnd = givenHomework(2, '2026-12-02T23:00:00Z');
      final daily = givenHomework(3, '2026-10-31T23:00:00Z', rule: 'FREQ=DAILY');

      // WHEN
      final agenda = agendaAt(now, homeworks: [atStart, atEnd, daily]);

      // THEN
      final dailyStarts = agenda.items.where((item) => item.id == 3).map((item) => item.start as DateTime);
      expect(agenda.items.where((item) => item.id != 3).map((item) => item.id), [1], reason: 'midnight Nov 4 is in');
      expect(tz.TZDateTime.from(dailyStarts.first, amsterdam).toString(), '2026-11-04 00:00:00.000+0100');
      expect(tz.TZDateTime.from(dailyStarts.last, amsterdam).toString(), '2026-12-02 00:00:00.000+0100');
      expect(dailyStarts.length, 29, reason: 'Nov 4 through Dec 2; midnight Dec 3 ends the window');
      expect(agenda.olderOverdueCount, 3, reason: 'Nov 1, 2 and 3, each counted once');
    });

    test("keeps today's occurrences of a completed repeating assignment and drops earlier ones", () {
      // GIVEN
      final now = DateTime.utc(2026, 11, 18, 6);
      final series = givenHomework(1, '2026-11-10T05:00:00Z', completed: true, rule: 'FREQ=DAILY');

      // WHEN
      final inAmsterdam = agendaAt(now, homeworks: [series]);
      final inLosAngeles = agendaAt(now, homeworks: [series], timeZone: losAngeles);

      // THEN
      expect(
        tz.TZDateTime.from(inAmsterdam.items.first.start, amsterdam).toString(),
        '2026-11-18 06:00:00.000+0100',
        reason: "today's 6 AM has passed but stays until midnight",
      );
      expect(
        tz.TZDateTime.from(inLosAngeles.items.first.start, losAngeles).toString(),
        '2026-11-17 21:00:00.000-0800',
        reason: 'it is still Nov 17 in Los Angeles',
      );
      expect(
        inAmsterdam.olderOverdueCount + inLosAngeles.olderOverdueCount,
        0,
        reason: 'a completed one is not overdue',
      );
    });

    test('moves an occurrence in the spring-forward gap to the hour after', () {
      // GIVEN
      final inAmsterdam = givenHomework(1, '2026-03-27T01:30:00Z', rule: 'FREQ=DAILY');
      final inLosAngeles = givenHomework(2, '2026-03-06T10:30:00Z', rule: 'FREQ=DAILY');

      // WHEN
      final amsterdamAgenda = agendaAt(DateTime.utc(2026, 3, 29, 12), homeworks: [inAmsterdam]);
      final losAngelesAgenda = agendaAt(DateTime.utc(2026, 3, 8, 20), homeworks: [inLosAngeles], timeZone: losAngeles);

      // THEN
      expect(
        amsterdamAgenda.items.map((item) => tz.TZDateTime.from(item.start, amsterdam).toString()),
        contains('2026-03-29 03:30:00.000+0200'),
        reason: '2:30 AM does not exist on Mar 29 in Amsterdam',
      );
      expect(
        losAngelesAgenda.items.map((item) => tz.TZDateTime.from(item.start, losAngeles).toString()),
        contains('2026-03-08 03:30:00.000-0700'),
        reason: '2:30 AM does not exist on Mar 8 in Los Angeles',
      );
    });

    test('places an occurrence in the fall-back overlap at its first instance', () {
      // GIVEN
      final inAmsterdam = givenHomework(1, '2026-10-23T00:30:00Z', rule: 'FREQ=DAILY');
      final inLosAngeles = givenHomework(2, '2026-10-30T08:30:00Z', rule: 'FREQ=DAILY');

      // WHEN
      final amsterdamAgenda = agendaAt(DateTime.utc(2026, 10, 25, 12), homeworks: [inAmsterdam]);
      final losAngelesAgenda = agendaAt(DateTime.utc(2026, 11, 1, 20), homeworks: [inLosAngeles], timeZone: losAngeles);

      // THEN
      expect(
        amsterdamAgenda.items.map((item) => (item.start as DateTime).toUtc().toIso8601String()),
        contains('2026-10-25T00:30:00.000Z'),
        reason: "Oct 25's 2:30 AM in Amsterdam is first on summer time, at 12:30 AM UTC",
      );
      expect(
        losAngelesAgenda.items.map((item) => (item.start as DateTime).toUtc().toIso8601String()),
        contains('2026-11-01T08:30:00.000Z'),
        reason: "Nov 1's 1:30 AM in Los Angeles is first on summer time, at 8:30 AM UTC",
      );
    });

    test('orders days by date and each day as the Planner does', () {
      // GIVEN
      final now = DateTime.utc(2026, 11, 18, 12);

      // WHEN
      final agenda = agendaAt(
        now,
        homeworks: [
          givenHomework(1, '2026-11-20T16:00:00Z'),
          givenHomework(2, '2026-11-12T16:00:00Z'),
          givenHomework(5, '2026-11-19T23:00:00Z', end: '2026-11-20T23:00:00Z', allDay: true),
        ],
      );

      // THEN
      expect(
        agenda.items.map((item) => item.id),
        [2, 5, 1],
        reason: "Nov 20's all-day assignment (11 PM UTC on Nov 19) leads that day in Amsterdam",
      );
    });
  });

  group('isOccurrenceOf', () {
    test('test_an_occurrence_of_the_series_is_one', () {
      // GIVEN
      final series = givenHomework(1, '2026-11-02T15:00:00Z', rule: 'FREQ=WEEKLY;BYDAY=MO');

      // THEN
      expect(PlannerHelper.isOccurrenceOf(series, DateTime.utc(2026, 11, 23, 15), amsterdam), isTrue);
      expect(PlannerHelper.isOccurrenceOf(series, DateTime.utc(2026, 11, 23, 15), losAngeles), isTrue);
    });

    test('test_a_skipped_or_untimely_start_is_not_one', () {
      // GIVEN
      final series = givenHomework(
        1,
        '2026-11-02T15:00:00Z',
        rule: 'FREQ=WEEKLY;BYDAY=MO',
        exceptions: ['2026-11-16T15:00:00Z'],
      );

      // THEN
      expect(
        PlannerHelper.isOccurrenceOf(series, DateTime.utc(2026, 11, 16, 15), amsterdam),
        isFalse,
        reason: 'Nov 16 is skipped',
      );
      expect(
        PlannerHelper.isOccurrenceOf(series, DateTime.utc(2026, 11, 23, 16), amsterdam),
        isFalse,
        reason: 'the series is at 15:00 UTC',
      );
      expect(
        PlannerHelper.isOccurrenceOf(series, DateTime.utc(2026, 11, 24, 15), amsterdam),
        isFalse,
        reason: 'the series repeats on Mondays',
      );
    });

    test('test_an_occurrence_keeps_the_wall_clock_of_the_zone_across_dst', () {
      // GIVEN
      final series = givenHomework(1, '2026-10-26T14:00:00Z', rule: 'FREQ=WEEKLY;BYDAY=MO');

      // THEN
      expect(
        PlannerHelper.isOccurrenceOf(series, DateTime.utc(2026, 11, 2, 14), amsterdam),
        isTrue,
        reason: '3 PM in Amsterdam, already on winter time',
      );
      expect(
        PlannerHelper.isOccurrenceOf(series, DateTime.utc(2026, 11, 2, 15), losAngeles),
        isTrue,
        reason: '7 AM in Los Angeles, which leaves summer time on Nov 1',
      );
      expect(PlannerHelper.isOccurrenceOf(series, DateTime.utc(2026, 11, 2, 14), losAngeles), isFalse);
    });

    test('test_an_all_day_occurrence_starts_at_local_midnight', () {
      // GIVEN
      final series = givenHomework(
        1,
        '2026-11-01T23:00:00Z',
        end: '2026-11-02T23:00:00Z',
        allDay: true,
        rule: 'FREQ=WEEKLY;BYDAY=MO',
      );

      // THEN
      expect(
        PlannerHelper.isOccurrenceOf(series, DateTime.utc(2026, 11, 8, 23), amsterdam),
        isTrue,
        reason: 'midnight Nov 9 in Amsterdam',
      );
    });

    test('test_an_occurrence_late_in_the_evening_west_of_utc_is_one', () {
      // GIVEN
      final series = givenHomework(1, '2026-11-03T07:30:00Z', rule: 'FREQ=DAILY', exceptions: ['2026-11-10T07:30:00Z']);

      // THEN
      expect(
        PlannerHelper.isOccurrenceOf(series, DateTime.utc(2026, 11, 4, 7, 30), losAngeles),
        isTrue,
        reason: '11:30 PM Nov 3 in Los Angeles, already Nov 4 in UTC',
      );
      expect(
        PlannerHelper.isOccurrenceOf(series, DateTime.utc(2026, 11, 10, 7, 30), losAngeles),
        isFalse,
        reason: "Nov 9's 11:30 PM is skipped",
      );
    });

    test('test_an_occurrence_in_the_fall_back_overlap_is_its_first_instance', () {
      // GIVEN
      final series = givenHomework(1, '2026-10-23T00:30:00Z', rule: 'FREQ=DAILY');

      // THEN
      expect(
        PlannerHelper.isOccurrenceOf(series, DateTime.utc(2026, 10, 25, 0, 30), amsterdam),
        isTrue,
        reason: 'the first 2:30 AM, still on summer time',
      );
      expect(
        PlannerHelper.isOccurrenceOf(series, DateTime.utc(2026, 10, 25, 1, 30), amsterdam),
        isFalse,
        reason: 'the series is not repeated at the second 2:30 AM',
      );
    });
  });

  group('reminderItemBounds', () {
    ReminderModel givenReminder(String startOfRange) =>
        ReminderModel.fromJson(givenReminderJson(startOfRange: startOfRange, offset: 1, offsetType: 2, homework: 1));

    test('test_a_repeating_all_day_item_is_bounded_by_the_occurrence_in_the_zone', () {
      // GIVEN
      final inAmsterdam = givenHomework(
        1,
        '2026-10-25T23:00:00Z',
        end: '2026-10-26T23:00:00Z',
        allDay: true,
        rule: 'FREQ=WEEKLY;BYDAY=MO',
      );
      final inLosAngeles = givenHomework(
        1,
        '2026-10-26T07:00:00Z',
        end: '2026-10-27T07:00:00Z',
        allDay: true,
        rule: 'FREQ=WEEKLY;BYDAY=MO',
      );

      // WHEN
      final (amsterdamStart, amsterdamEnd) = PlannerHelper.reminderItemBounds(
        inAmsterdam,
        givenReminder('2026-10-31T23:00:00Z'),
        amsterdam,
      )!;
      final (losAngelesStart, losAngelesEnd) = PlannerHelper.reminderItemBounds(
        inLosAngeles,
        givenReminder('2026-11-01T07:00:00Z'),
        losAngeles,
      )!;

      // THEN
      expect(amsterdamStart.toUtc().toIso8601String(), '2026-11-01T23:00:00.000Z', reason: 'midnight Nov 2');
      expect(amsterdamEnd.toUtc().toIso8601String(), '2026-11-02T23:00:00.000Z', reason: 'midnight Nov 3');
      expect(
        losAngelesStart.toUtc().toIso8601String(),
        '2026-11-02T08:00:00.000Z',
        reason: 'midnight Nov 2, after the series left summer time',
      );
      expect(losAngelesEnd.toUtc().toIso8601String(), '2026-11-03T08:00:00.000Z', reason: 'midnight Nov 3');
    });

    test('test_a_repeating_item_has_no_bounds_for_an_offset_type_this_app_version_does_not_know', () {
      // GIVEN
      final series = givenHomework(1, '2026-10-26T15:00:00Z', rule: 'FREQ=WEEKLY;BYDAY=MO');
      final reminder = ReminderModel.fromJson(
        givenReminderJson(startOfRange: '2026-11-01T15:00:00Z', offset: 1, offsetType: 99, homework: 1),
      );

      // WHEN
      final bounds = PlannerHelper.reminderItemBounds(series, reminder, amsterdam);

      // THEN
      expect(bounds, isNull, reason: 'which occurrence it is for can not be known');
    });

    test('test_a_one_off_item_is_bounded_by_itself', () {
      // GIVEN
      final item = givenHomework(1, '2026-11-02T15:00:00Z');

      // WHEN
      final (start, end) = PlannerHelper.reminderItemBounds(item, givenReminder('2026-11-01T15:00:00Z'), amsterdam)!;

      // THEN
      expect(start, item.start);
      expect(end, item.end);
    });
  });
}
