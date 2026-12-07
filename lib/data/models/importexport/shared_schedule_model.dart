import 'dart:ui';

import 'package:collection/collection.dart';
import 'package:heliumapp/data/models/planner/course_schedule_model.dart';
import 'package:heliumapp/data/models/planner/grade_scale_band_model.dart';
import 'package:heliumapp/utils/color_helpers.dart';
import 'package:heliumapp/utils/conversion_helpers.dart';
import 'package:heliumapp/utils/grade_scale_constants.dart';

class SharedScheduleModel {
  final String scope;
  final SharedCourseGroupModel? courseGroup;
  final List<SharedCourseModel> courses;
  final int numHomework;
  final int numResources;

  SharedScheduleModel({
    required this.scope,
    required this.courseGroup,
    required this.courses,
    required this.numHomework,
    required this.numResources,
  });

  bool get sharesCourseGroup => scope == 'course_group';

  factory SharedScheduleModel.fromJson(Map<String, dynamic> json) {
    final schedule = json['schedule'] as Map<String, dynamic>;
    final courseGroups = schedule['course_groups'] as List<dynamic>;
    final courseGroup = courseGroups.firstOrNull;
    final categories = (schedule['categories'] as List<dynamic>).groupListsBy((category) => category['course'] as int);
    final courseSchedules = (schedule['course_schedules'] as List<dynamic>).groupListsBy(
      (courseSchedule) => courseSchedule['course'] as int,
    );
    return SharedScheduleModel(
      scope: json['scope'],
      courseGroup: courseGroup == null ? null : SharedCourseGroupModel.fromJson(courseGroup),
      courses: (schedule['courses'] as List<dynamic>)
          .map(
            (course) => SharedCourseModel.fromJson(
              course,
              categories: categories[course['id']] ?? const [],
              schedules: courseSchedules[course['id']] ?? const [],
            ),
          )
          .toList(),
      numHomework: json['num_homework'],
      numResources: json['num_resources'],
    );
  }
}

class SharedCourseGroupModel {
  final String title;
  final DateTime startDate;
  final DateTime endDate;
  final int? gradeScaleTemplate;

  SharedCourseGroupModel({
    required this.title,
    required this.startDate,
    required this.endDate,
    required this.gradeScaleTemplate,
  });

  factory SharedCourseGroupModel.fromJson(Map<String, dynamic> json) {
    return SharedCourseGroupModel(
      title: json['title'],
      startDate: DateTime.parse(json['start_date']),
      endDate: DateTime.parse(json['end_date']),
      gradeScaleTemplate: (json['grade_scale'] as List<dynamic>).isEmpty
          ? null
          : json['grade_scale_template'] ?? GradeScaleTemplate.custom,
    );
  }
}

class SharedCourseModel {
  final String title;
  final Color color;
  final String room;
  final bool isOnline;
  final double credits;
  final Uri? website;
  final String teacherName;
  final String teacherEmail;
  final String startDate;
  final String endDate;
  final List<GradeScaleBandModel>? gradeScale;
  final int? gradeScaleTemplate;
  final int categoryCount;
  final bool hasWeightedGrading;
  final List<CourseScheduleModel> schedules;

  SharedCourseModel({
    required this.title,
    required this.color,
    required this.room,
    required this.isOnline,
    required this.credits,
    required this.website,
    required this.teacherName,
    required this.teacherEmail,
    required this.startDate,
    required this.endDate,
    required this.gradeScale,
    required this.gradeScaleTemplate,
    required this.categoryCount,
    required this.hasWeightedGrading,
    required this.schedules,
  });

  bool get hasCustomGradeScale => gradeScale != null && gradeScaleTemplate == null;

  factory SharedCourseModel.fromJson(
    Map<String, dynamic> json, {
    required List<dynamic> categories,
    required List<dynamic> schedules,
  }) {
    return SharedCourseModel(
      title: json['title'],
      color: HeliumColors.hexToColor(json['color']),
      room: json['room'],
      isOnline: json['is_online'],
      credits: toDouble(json['credits'])!,
      website: toUri(json['website']),
      teacherName: json['teacher_name'],
      teacherEmail: json['teacher_email'],
      startDate: json['start_date'],
      endDate: json['end_date'],
      gradeScale: json['grade_scale'] == null ? null : GradeScaleBandModel.listFromJson(json['grade_scale']),
      gradeScaleTemplate: json['grade_scale_template'],
      categoryCount: categories.length,
      hasWeightedGrading: categories.any((category) => toDouble(category['weight'])! > 0),
      schedules: schedules.map((schedule) => CourseScheduleModel.fromJson(schedule)).toList(),
    );
  }
}
