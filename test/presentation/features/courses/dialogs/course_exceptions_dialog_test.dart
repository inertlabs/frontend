import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/features/courses/dialogs/course_exceptions_dialog.dart';
import 'package:heliumapp/presentation/ui/layout/page_header.dart';

void main() {
  final holidays = [DateTime(2026, 11, 26), DateTime(2026, 11, 27)];
  const scheduleLabels = {1: 'Mon, Wed 9:00 AM - 9:50 AM', 2: 'Wed 2:00 PM - 3:50 PM'};

  CourseExceptionsDraft givenDraftWithSchedules() => CourseExceptionsDraft(
    exceptions: [DateTime(2026, 11, 26)],
    scheduleLabels: scheduleLabels,
    scheduleExceptions: {
      2: [DateTime(2026, 11, 18)],
    },
  );

  Future<void> givenDialogIsOpen(WidgetTester tester, Future<Object?> Function(BuildContext context) open) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(onPressed: () => open(context), child: const Text('open')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester) async {
    tester.widget<IconButton>(find.byKey(const Key(PageHeader.saveButtonKey))).onPressed!();
    await tester.pumpAndSettle();
  }

  void removeFirstDate(CourseExceptionsDraft draft) {
    final first = draft.entries.first;
    draft.remove(first.date, first.scheduleId);
  }

  group('CourseExceptionsDraft', () {
    test('removing a date leaves the edited dates to return', () {
      // GIVEN
      final draft = CourseExceptionsDraft(exceptions: holidays);

      // WHEN
      removeFirstDate(draft);

      // THEN
      expect(draft.exceptions, [DateTime(2026, 11, 27)]);
    });

    test('without schedules, saves cancellations for all meetings only', () {
      // GIVEN
      final draft = CourseExceptionsDraft(exceptions: holidays);

      // WHEN
      removeFirstDate(draft);

      // THEN
      expect(draft.exceptions, [DateTime(2026, 11, 27)]);
      expect(draft.scheduleExceptions, isEmpty);
      expect(holidays, [DateTime(2026, 11, 26), DateTime(2026, 11, 27)], reason: 'the given list is left as is');
    });

    test('with schedules, each date keeps its scope and is removed from it', () {
      // GIVEN
      final draft = givenDraftWithSchedules();

      // WHEN
      removeFirstDate(draft);

      // THEN
      expect(draft.scheduleExceptions, {1: <DateTime>[], 2: <DateTime>[]});
      expect(draft.exceptions, [DateTime(2026, 11, 26)]);
    });

    test('with schedules, labels all-meeting and per-meeting dates', () {
      // GIVEN
      final localizations = lookupAppLocalizations(const Locale('en'));

      // WHEN
      final draft = givenDraftWithSchedules();

      // THEN
      expect(draft.showsScopes, isTrue);
      expect(
        [for (final entry in draft.entries) (entry.date, draft.scopeLabel(localizations, entry.scheduleId))],
        [(DateTime(2026, 11, 18), 'Wed 2:00 PM - 3:50 PM'), (DateTime(2026, 11, 26), 'All meetings')],
      );
    });
  });

  testWidgets('confirming without changes returns nothing', (tester) async {
    // GIVEN
    List<DateTime>? result = const [];
    await givenDialogIsOpen(
      tester,
      (context) async => result = await showDialog<List<DateTime>>(
        context: context,
        builder: (_) => CourseExceptionsDialog(title: 'Holidays', exceptions: holidays),
      ),
    );

    // WHEN
    await confirm(tester);

    // THEN
    expect(result, isNull);
  });

  testWidgets('a failed save keeps the dialog open with the error', (tester) async {
    // GIVEN
    await givenDialogIsOpen(
      tester,
      (context) => showCourseExceptionsDialog(
        context: context,
        courseExceptions: holidays,
        onConfirm: (_, _) async => 'Could not save cancellations.',
      ),
    );

    // WHEN
    await tester.tap(find.byTooltip('Remove').first);
    await tester.pumpAndSettle();
    await confirm(tester);

    // THEN
    expect(find.text('Cancellations'), findsOneWidget);
    expect(find.text('Could not save cancellations.'), findsOneWidget);
    expect(find.byTooltip('Remove'), findsOneWidget);
  });

  testWidgets('with schedules, dates cancelled for the term show as read-only', (tester) async {
    // GIVEN
    await givenDialogIsOpen(
      tester,
      (context) => showCourseExceptionsDialog(
        context: context,
        courseExceptions: [DateTime(2026, 11, 26)],
        scheduleLabels: scheduleLabels,
        scheduleExceptions: {
          2: [DateTime(2026, 11, 18)],
        },
        courseGroupExceptions: [DateTime(2026, 11, 27)],
        onConfirm: (_, _) async => null,
      ),
    );

    // THEN
    expect(find.text('Also cancelled via Holidays & Breaks'), findsOneWidget);
  });
}
