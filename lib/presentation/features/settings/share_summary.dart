import 'dart:ui';

import 'package:heliumapp/data/models/importexport/shared_schedule_model.dart';
import 'package:heliumapp/data/models/planner/category_model.dart';
import 'package:heliumapp/data/models/planner/course_schedule_model.dart';
import 'package:heliumapp/presentation/features/settings/share_scope.dart';
import 'package:heliumapp/utils/grade_scale_constants.dart';
import 'package:heliumapp/utils/sort_helpers.dart';

/// What a share link carries, built the same way from the sharer's schedule
/// and from the recipient's preview, so both sides show the same card.
sealed class ShareSummary {
  final String title;
  final DateTime startDate;
  final DateTime endDate;
  final int? gradeScaleTemplate;
  final int assignmentCount;
  final int resourceCount;

  const ShareSummary({
    required this.title,
    required this.startDate,
    required this.endDate,
    required this.gradeScaleTemplate,
    required this.assignmentCount,
    required this.resourceCount,
  });

  factory ShareSummary.fromSchedule(ShareableSchedule schedule, List<CategoryModel> categories, ShareScope scope) {
    if (scope.courseGroupId case final courseGroupId?) {
      final group = schedule.courseGroups.firstWhere((group) => group.id == courseGroupId);
      final courses = schedule.courses.where((course) => course.courseGroup == courseGroupId);
      return GroupShareSummary(
        title: group.title,
        startDate: group.startDate,
        endDate: group.endDate,
        gradeScaleTemplate: group.gradeScale.isEmpty ? null : group.gradeScaleTemplate ?? GradeScaleTemplate.custom,
        assignmentCount: courses.fold(0, (total, course) => total + course.numHomework!),
        resourceCount: group.numResources,
        classes: [for (final course in courses) (title: course.title, color: course.color)],
      );
    }

    final course = schedule.courses.firstWhere((course) => course.id == scope.courseId);
    return ClassShareSummary(
      title: course.title,
      color: course.color,
      teacherName: course.teacherName,
      teacherEmail: course.teacherEmail,
      website: course.website,
      isOnline: course.isOnline,
      room: course.room,
      credits: course.credits,
      categoryCount: categories.where((category) => category.course == course.id).length,
      hasWeightedGrading: course.hasWeightedGrading!,
      schedules: course.schedules,
      startDate: course.startDate,
      endDate: course.endDate,
      gradeScaleTemplate: course.hasCustomGradeScale ? GradeScaleTemplate.custom : course.gradeScaleTemplate,
      assignmentCount: course.numHomework!,
      resourceCount: course.numResources!,
    );
  }

  factory ShareSummary.fromShared(SharedScheduleModel schedule) {
    if (schedule.courseGroup case final group?) {
      return GroupShareSummary(
        title: group.title,
        startDate: group.startDate,
        endDate: group.endDate,
        gradeScaleTemplate: group.gradeScaleTemplate,
        assignmentCount: schedule.numHomework,
        resourceCount: schedule.numResources,
        classes: [for (final course in schedule.courses) (title: course.title, color: course.color)],
      );
    }

    final course = schedule.courses.single;
    return ClassShareSummary(
      title: course.title,
      color: course.color,
      teacherName: course.teacherName,
      teacherEmail: course.teacherEmail,
      website: course.website,
      isOnline: course.isOnline,
      room: course.room,
      credits: course.credits,
      categoryCount: course.categoryCount,
      hasWeightedGrading: course.hasWeightedGrading,
      schedules: course.schedules,
      startDate: DateTime.parse(course.startDate),
      endDate: DateTime.parse(course.endDate),
      gradeScaleTemplate: course.hasCustomGradeScale ? GradeScaleTemplate.custom : course.gradeScaleTemplate,
      assignmentCount: schedule.numHomework,
      resourceCount: schedule.numResources,
    );
  }
}

class ClassShareSummary extends ShareSummary {
  final Color color;
  final String teacherName;
  final String teacherEmail;
  final Uri? website;
  final bool isOnline;
  final String room;
  final double credits;
  final int categoryCount;
  final bool hasWeightedGrading;
  final List<CourseScheduleModel> schedules;

  const ClassShareSummary({
    required super.title,
    required this.color,
    required this.teacherName,
    required this.teacherEmail,
    required this.website,
    required this.isOnline,
    required this.room,
    required this.credits,
    required this.categoryCount,
    required this.hasWeightedGrading,
    required this.schedules,
    required super.startDate,
    required super.endDate,
    required super.gradeScaleTemplate,
    required super.assignmentCount,
    required super.resourceCount,
  });
}

class GroupShareSummary extends ShareSummary {
  final List<({String title, Color color})> classes;

  GroupShareSummary({
    required super.title,
    required super.startDate,
    required super.endDate,
    required super.gradeScaleTemplate,
    required super.assignmentCount,
    required super.resourceCount,
    required List<({String title, Color color})> classes,
  }) : classes = [...classes]..sort((a, b) => Sort.compareNatural(a.title, b.title));
}
