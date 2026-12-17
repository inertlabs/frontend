import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/data/models/planner/grade_category_model.dart';
import 'package:heliumapp/data/models/planner/homework_series_item_model.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/features/grades/dialogs/grade_projection_tab.dart';
import 'package:heliumapp/utils/grade_helpers.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../../mocks/mock_models.dart';

void main() {
  setUpAll(() {
    tz_data.initializeTimeZones();
  });

  group('GradeProjectionTab', () {
    test('in GPA mode, starts the projected term GPA at the current one', () {
      // GIVEN
      final category = GradeCategoryModel(
        id: 1,
        title: 'Project',
        overallGrade: 100,
        weight: 0,
        color: Colors.blue,
        gradeByWeight: 100,
        numHomework: 1,
        numHomeworkGraded: 0,
        pointsEarned: 80,
        pointsPossible: 100,
        homeworkSeries: const [],
      );
      final assignment = HomeworkSeriesItemModel(
        id: 10,
        title: 'Final Project',
        start: DateTime.parse('2026-12-10T16:00:00Z'),
        categoryId: 1,
        courseId: 1,
        pointsPossible: 100,
        graded: false,
      );
      final projectedGrade = GradeHelper.calculateProjectedGrade(
        categories: [category],
        ungradedAssignments: [assignment],
        projections: GradeHelper.defaultProjections(
          categories: [category],
          ungradedAssignments: [assignment],
          currentOverallGrade: 80,
        ),
        pointsEarned: 80,
        pointsPossible: 100,
      );

      // WHEN
      final status = GradeProjectionTab.projectedGpaStatus(
        lookupAppLocalizations(const Locale('en')),
        MockModels.createGradeCalculatorGpa(),
        projectedGrade,
        includeCumulative: true,
      );

      // THEN
      expect(
        status.text,
        'Projected: B- in this class, GPA 2.85',
        reason:
            'the final starts at the class\'s current 80%, so the class stays a B- (2.7), shown with its letter, '
            'and the term GPA stays (2.7 + 3.0) / 2 = 2.85, with no change shown',
      );
      expect(status.holdsOrImproves, isTrue);
    });

    test('renders an all-day due date on the user\'s calendar day at a positive offset', () {
      // GIVEN
      final amsterdamMidnight = DateTime.parse('2026-09-24T22:00:00Z');

      // WHEN
      final text = GradeProjectionTab.dueDateText(amsterdamMidnight, tz.getLocation('Europe/Amsterdam'));

      // THEN
      expect(text, 'Fri, Sep 25');
    });

    test('renders an all-day due date unchanged at a negative offset', () {
      // GIVEN
      final losAngelesMidnight = DateTime.parse('2026-09-25T07:00:00Z');

      // WHEN
      final text = GradeProjectionTab.dueDateText(losAngelesMidnight, tz.getLocation('America/Los_Angeles'));

      // THEN
      expect(text, 'Fri, Sep 25');
    });
  });
}
