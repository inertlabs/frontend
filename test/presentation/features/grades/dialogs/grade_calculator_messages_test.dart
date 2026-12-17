import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/data/models/planner/grade_scale_band_model.dart';
import 'package:heliumapp/data/models/planner/needed_grade_model.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/features/grades/dialogs/grade_calculator_messages.dart';

import '../../../../mocks/mock_models.dart';

void main() {
  final messages = GradeCalculatorMessages(lookupAppLocalizations(const Locale('en')));

  NeededGradeModel givenGpaResult(NeededGradeState state, GradeScaleBandModel band) => NeededGradeModel(
    state: state,
    neededGrade: state == NeededGradeState.gpaUnreachable ? 0 : 88,
    weighted: true,
    assignment: state == NeededGradeState.gpaUnreachable
        ? null
        : NeededGradeAssignmentModel(id: 9, title: 'Final', pointsPossible: 40, neededPoints: 35.2),
    gradeBand: band,
  );

  group('GradeCalculatorMessages', () {
    test('in GPA mode, names the band the class needs and the term GPA it brings', () {
      // GIVEN
      final result = givenGpaResult(
        NeededGradeState.achievable,
        const GradeScaleBandModel(minGrade: 87, gradePoint: 3.3, label: 'B+'),
      );

      // WHEN
      final message = messages.gpaResult(
        result,
        result.gradeBand!,
        desiredGpa: 2.95,
        gpa: MockModels.createGradeCalculatorGpa(),
        categoryTitle: 'Exams',
      );

      // THEN
      expect(
        message,
        contains('(35.2 / 40 points) on "Final" to reach B+ (87%+) in this class, for a term GPA of 3.15.'),
      );
    });

    test('in GPA mode, says when even the top band falls short', () {
      // GIVEN
      final result = givenGpaResult(
        NeededGradeState.gpaUnreachable,
        const GradeScaleBandModel(minGrade: 97, gradePoint: 4.0, label: 'A+'),
      );

      // WHEN
      final message = messages.gpaResult(
        result,
        result.gradeBand!,
        desiredGpa: 2.95,
        gpa: MockModels.createGradeCalculatorGpa(),
        categoryTitle: 'Exams',
      );

      // THEN
      expect(message, "Even A+ (97%+) in this class can't bring your term GPA to 2.95.");
    });

    test('shows the score needed on the assignment for the desired grade', () {
      // GIVEN
      final result = NeededGradeModel(
        state: NeededGradeState.achievable,
        neededGrade: 77.5,
        weighted: true,
        assignment: NeededGradeAssignmentModel(id: 9, title: 'Final', pointsPossible: 100, neededPoints: 77.5),
      );

      // WHEN
      final message = messages.assignmentResult(result, result.assignment!, desiredGrade: 85);

      // THEN
      expect(message, contains('score 77.5% on "Final"'));
    });
  });
}
