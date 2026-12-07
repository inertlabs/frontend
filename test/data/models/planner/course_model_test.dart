import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/data/models/planner/course_model.dart';

import '../../../helpers/planner_helper.dart';

void main() {
  group('CourseModel', () {
    test('reads the class grade scale', () {
      // WHEN
      final withPreset = CourseModel.fromJson(givenCourseJson(gradeScaleTemplate: 1));
      final withoutPreset = CourseModel.fromJson(givenCourseJson());

      // THEN
      expect(withPreset.gradeScaleTemplate, 1);
      expect(withoutPreset.gradeScaleTemplate, isNull);
    });

    test('has a custom grade scale only when its own bands match no preset', () {
      // GIVEN
      final bands = [
        {'min_grade': 0, 'grade_point': 0, 'label': 'F'},
        {'min_grade': 50, 'grade_point': 1, 'label': 'P'},
      ];

      // WHEN
      final custom = CourseModel.fromJson(givenCourseJson(gradeScale: bands));
      final preset = CourseModel.fromJson(givenCourseJson(gradeScale: givenGradeScaleJson(), gradeScaleTemplate: 1));
      final group = CourseModel.fromJson(givenCourseJson());

      // THEN
      expect(custom.gradeScale, hasLength(2));
      expect(custom.hasCustomGradeScale, isTrue);
      expect(preset.hasCustomGradeScale, isFalse);
      expect(group.gradeScale, isNull);
      expect(group.hasCustomGradeScale, isFalse);
    });
  });
}
