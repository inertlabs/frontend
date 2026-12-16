import 'dart:math';

import 'package:collection/collection.dart';
import 'package:heliumapp/data/models/planner/category_model.dart';
import 'package:heliumapp/data/models/planner/course_model.dart';
import 'package:heliumapp/utils/date_time_helpers.dart';
import 'package:heliumapp/utils/grade_helpers.dart';

class PriorityHelpers {
  PriorityHelpers._();

  /// The suggested starting priority, on the slider's stored scale, for a new
  /// assignment in [category] of [course]: its share of the class grade,
  /// raised for a class at or near risk, behind pace, or with more credits
  /// than its term's average.
  static double suggest({
    required CourseModel course,
    required CategoryModel category,
    required List<CategoryModel> courseCategories,
    required List<CourseModel> courses,
    required double atRiskThreshold,
    required double onTrackTolerance,
  }) {
    final isWeighted = courseCategories.any((c) => c.weight > 0);
    if (isWeighted && category.weight <= 0) return 20;

    final numInCategory = category.numHomework!;
    final share = numInCategory >= 3 ? category.weight / (numInCategory + 1) : category.weight;
    final base = !isWeighted
        ? 5
        : switch (share) {
            < 2.5 => 3,
            < 5 => 4,
            < 10 => 5,
            < 15 => 6,
            < 25 => 7,
            _ => 8,
          };

    final grade = GradeHelper.parseGrade(course.currentGrade);
    final gradeAdjustment = course.numHomeworkGraded! > 0 && grade != null
        ? GradeHelper.gradeUrgency(grade, atRiskThreshold, onTrackTolerance) - 1
        : 0;
    final paceStatus = GradeHelper.paceStatus(
      numHomework: course.numHomework!,
      numHomeworkCompleted: course.numHomeworkCompleted!,
      timePercent: HeliumDateTime.getPercentDiffBetween(course.startDate, course.endDate),
      onTrackTolerance: onTrackTolerance,
    );
    final termCredits = courses.where((c) => c.courseGroup == course.courseGroup).map((c) => c.credits);
    final adjustment =
        gradeAdjustment + (paceStatus == PaceStatus.behind ? 1 : 0) + (course.credits > termCredits.average ? 1 : 0);

    return min(base + min(adjustment, 2), 9) * 10.0;
  }
}
