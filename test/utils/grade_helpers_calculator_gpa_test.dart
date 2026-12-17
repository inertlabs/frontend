import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/utils/format_helpers.dart';
import 'package:heliumapp/utils/grade_helpers.dart';
import 'package:heliumapp/utils/grade_scale_constants.dart';

import '../mocks/mock_models.dart';

void main() {
  final plusMinus = GradeScaleTemplate.scales[2]!;

  group('GradeHelper.defaultDesiredGpa', () {
    test('asks for a step above the term GPA', () {
      // WHEN
      final goal = GradeHelper.defaultDesiredGpa(termGpa: 2.85, gradeScale: plusMinus, step: 0.1);

      // THEN
      expect(HeliumNumber.format(goal, fractionDigits: 2), '2.95');
    });
  });

  group('GradeHelper.canCalculateGpa', () {
    test('a class with credits and a grade scale in a term can calculate GPA', () {
      // GIVEN
      final course = MockModels.createGradeCourse(credits: 3, gradePoint: 2.7, gradeScale: plusMinus);
      final group = MockModels.createGradeCourseGroup(gpa: 2.85, courses: [course]);

      // WHEN
      final canCalculate = GradeHelper.canCalculateGpa(course, group);

      // THEN
      expect(canCalculate, isTrue);
    });

    test('disables Term GPA when the class has no credits', () {
      // GIVEN
      final course = MockModels.createGradeCourse(credits: 0, gradePoint: 2.7, gradeScale: plusMinus);
      final group = MockModels.createGradeCourseGroup(gpa: 2.85, courses: [course]);

      // WHEN
      final canCalculate = GradeHelper.canCalculateGpa(course, group);

      // THEN
      expect(canCalculate, isFalse);
    });

    test('has no GPA to calculate when the class has no grade scale', () {
      // GIVEN
      final course = MockModels.createGradeCourse(credits: 3);
      final group = MockModels.createGradeCourseGroup(gpa: 2.85, courses: [course]);

      // WHEN
      final canCalculate = GradeHelper.canCalculateGpa(course, group);

      // THEN
      expect(canCalculate, isFalse);
    });

    test('has no GPA to calculate for a class outside any term', () {
      // GIVEN
      final course = MockModels.createGradeCourse(credits: 3, gradePoint: 2.7, gradeScale: plusMinus);

      // WHEN
      final canCalculate = GradeHelper.canCalculateGpa(course, null);

      // THEN
      expect(canCalculate, isFalse);
    });
  });
}
