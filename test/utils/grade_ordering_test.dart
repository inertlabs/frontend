import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/data/models/planner/grade_category_model.dart';
import 'package:heliumapp/data/models/planner/grade_course_model.dart';
import 'package:heliumapp/data/models/planner/homework_series_item_model.dart';
import 'package:heliumapp/utils/sort_helpers.dart';

HomeworkSeriesItemModel _assignment(
  int id,
  DateTime start, {
  double? impactScore,
  double? pointsPossible,
  bool graded = false,
}) {
  return HomeworkSeriesItemModel(
    id: id,
    title: 'Assignment $id',
    start: start,
    categoryId: 1,
    courseId: 1,
    graded: graded,
    impactScore: impactScore,
    pointsPossible: pointsPossible,
  );
}

GradeCourseModel _course(List<HomeworkSeriesItemModel> homeworkSeries) {
  return GradeCourseModel(
    id: 1,
    title: 'Biology',
    overallGrade: 85,
    credits: 3,
    gradePoint: null,
    gradeScale: const [],
    color: Colors.blue,
    numHomework: homeworkSeries.length,
    numHomeworkCompleted: 0,
    numHomeworkGraded: 0,
    pointsEarned: 0,
    pointsPossible: 0,
    categories: const [],
    homeworkSeries: homeworkSeries,
  );
}

GradeCategoryModel _category(int id, String title) {
  return GradeCategoryModel(
    id: id,
    title: title,
    overallGrade: 0,
    weight: 0,
    color: Colors.blue,
    gradeByWeight: null,
    numHomework: 0,
    numHomeworkGraded: 0,
    pointsEarned: 0,
    pointsPossible: 0,
    homeworkSeries: const [],
  );
}

void main() {
  group('GradeCourseModel.ungradedAssignments', () {
    test('orders by impact descending, then unscored after scored, ties and unscored by earliest due', () {
      // GIVEN
      final course = _course([
        _assignment(1, DateTime.utc(2026, 3, 20), impactScore: 2.0),
        _assignment(2, DateTime.utc(2026, 3, 15), impactScore: 5.0),
        _assignment(3, DateTime.utc(2026, 3, 1)),
        _assignment(4, DateTime.utc(2026, 3, 10), impactScore: 2.0),
        _assignment(5, DateTime.utc(2026, 3, 25)),
        _assignment(6, DateTime.utc(2026, 2, 1), impactScore: 9.0, graded: true),
      ]);

      // WHEN
      final ordered = course.ungradedAssignments;

      // THEN
      expect(ordered.map((item) => item.id).toList(), [2, 4, 1, 3, 5]);
    });

    test('points-based class orders by points possible, then earliest due', () {
      // GIVEN
      final course = _course([
        _assignment(1, DateTime.utc(2026, 4, 20), pointsPossible: 100),
        _assignment(2, DateTime.utc(2026, 4, 1), pointsPossible: 20),
        _assignment(3, DateTime.utc(2026, 4, 10), pointsPossible: 100),
        _assignment(4, DateTime.utc(2026, 5, 10), pointsPossible: 150),
      ]);

      // WHEN
      final ordered = course.ungradedAssignments;

      // THEN
      expect(ordered.map((item) => item.id).toList(), [4, 3, 1, 2]);
    });

    test('points-based class with no impact scores orders by earliest due', () {
      // GIVEN
      final course = _course([
        _assignment(1, DateTime.utc(2026, 4, 20)),
        _assignment(2, DateTime.utc(2026, 4, 1)),
        _assignment(3, DateTime.utc(2026, 4, 10)),
      ]);

      // WHEN
      final ordered = course.ungradedAssignments;

      // THEN
      expect(ordered.map((item) => item.id).toList(), [2, 3, 1]);
    });
  });

  group('Sort.byGradeCategoryTitle', () {
    test('sorts case-insensitively with Uncategorized last', () {
      // GIVEN
      final categories = [
        _category(1, 'Uncategorized'),
        _category(2, 'quizzes'),
        _category(3, 'Exams'),
        _category(4, 'Homework'),
      ];

      // WHEN
      Sort.byGradeCategoryTitle(categories);

      // THEN
      expect(categories.map((category) => category.title).toList(), ['Exams', 'Homework', 'quizzes', 'Uncategorized']);
    });
  });
}
