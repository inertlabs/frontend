import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/data/models/planner/grade_category_model.dart';
import 'package:heliumapp/data/models/planner/homework_series_item_model.dart';
import 'package:heliumapp/utils/grade_helpers.dart';

import '../mocks/mock_models.dart';

void main() {
  group('GradeHelper.atRiskCalculatorGoal', () {
    test('a weighted class with one assignment left in a category gets the threshold', () {
      // GIVEN
      final course = MockModels.createGradeCourse(
        categories: [_createCategory(id: 1, weight: 40, numHomework: 3, numHomeworkGraded: 2)],
      );

      // WHEN
      final goal = GradeHelper.atRiskCalculatorGoal(course, 70);

      // THEN
      expect(goal, 70);
    });

    test('a weighted class with no category down to one assignment opens as-is', () {
      // GIVEN
      final course = MockModels.createGradeCourse(
        categories: [
          _createCategory(id: 1, weight: 40, numHomework: 3, numHomeworkGraded: 1),
          _createCategory(id: 2, weight: 60, numHomework: 2, numHomeworkGraded: 2),
        ],
        homeworkSeries: [_createAssignment(id: 1, categoryId: 1), _createAssignment(id: 2, categoryId: 1)],
      );

      // WHEN
      final goal = GradeHelper.atRiskCalculatorGoal(course, 70);

      // THEN
      expect(goal, isNull);
    });

    test('a points-based class with ungraded work gets the threshold', () {
      // GIVEN
      final course = MockModels.createGradeCourse(
        categories: [_createCategory(id: 1, weight: 0, numHomework: 4, numHomeworkGraded: 1)],
        homeworkSeries: [_createAssignment(id: 1, categoryId: 1)],
      );

      // WHEN
      final goal = GradeHelper.atRiskCalculatorGoal(course, 65);

      // THEN
      expect(goal, 65);
    });

    test('a points-based class with everything graded opens as-is', () {
      // GIVEN
      final course = MockModels.createGradeCourse(
        categories: [_createCategory(id: 1, weight: 0, numHomework: 2, numHomeworkGraded: 2)],
      );

      // WHEN
      final goal = GradeHelper.atRiskCalculatorGoal(course, 65);

      // THEN
      expect(goal, isNull);
    });
  });
}

GradeCategoryModel _createCategory({
  required int id,
  required double weight,
  required int numHomework,
  required int numHomeworkGraded,
}) {
  return GradeCategoryModel(
    id: id,
    title: 'Category $id',
    overallGrade: 60,
    weight: weight,
    color: const Color(0xFF000000),
    gradeByWeight: null,
    trend: null,
    numHomework: numHomework,
    numHomeworkGraded: numHomeworkGraded,
    pointsEarned: 0,
    pointsPossible: 0,
    homeworkSeries: [],
  );
}

HomeworkSeriesItemModel _createAssignment({required int id, required int categoryId}) {
  return HomeworkSeriesItemModel(
    id: id,
    title: 'Assignment $id',
    start: DateTime(2026, 11, id),
    categoryId: categoryId,
    courseId: 1,
    pointsPossible: 100,
    graded: false,
  );
}
