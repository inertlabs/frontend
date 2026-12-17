import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/data/models/planner/grade_category_model.dart';
import 'package:heliumapp/utils/grade_helpers.dart';

GradeCategoryModel _category({
  required int id,
  required String title,
  required double weight,
  required double pointsEarned,
  required double pointsPossible,
}) {
  return GradeCategoryModel(
    id: id,
    title: title,
    overallGrade: pointsEarned / pointsPossible * 100,
    weight: weight,
    color: const Color(0xFF2196F3),
    gradeByWeight: weight > 0 ? pointsEarned / pointsPossible * weight : null,
    numHomework: 1,
    numHomeworkGraded: 1,
    pointsEarned: pointsEarned,
    pointsPossible: pointsPossible,
    homeworkSeries: const [],
  );
}

void main() {
  test('weighted class with weights summing under 100 divides by the total weight counted', () {
    // GIVEN
    final categories = [
      _category(id: 1, title: 'Homework', weight: 30, pointsEarned: 90, pointsPossible: 100),
      _category(id: 2, title: 'Exams', weight: 50, pointsEarned: 70, pointsPossible: 100),
    ];

    // WHEN
    final projected = GradeHelper.calculateProjectedGrade(
      categories: categories,
      ungradedAssignments: const [],
      projections: const {},
      pointsEarned: 160,
      pointsPossible: 200,
    );

    // THEN
    expect(projected, closeTo(77.5, 0.001));
  });

  test('zero-weight Uncategorized with graded work never counts in a weighted class', () {
    // GIVEN
    final categories = [
      _category(id: 1, title: 'Homework', weight: 30, pointsEarned: 90, pointsPossible: 100),
      _category(id: 2, title: 'Exams', weight: 50, pointsEarned: 70, pointsPossible: 100),
      _category(id: 3, title: 'Uncategorized', weight: 0, pointsEarned: 10, pointsPossible: 100),
    ];

    // WHEN
    final projected = GradeHelper.calculateProjectedGrade(
      categories: categories,
      ungradedAssignments: const [],
      projections: const {},
      pointsEarned: 170,
      pointsPossible: 300,
    );

    // THEN
    expect(projected, closeTo(77.5, 0.001));
  });
}
