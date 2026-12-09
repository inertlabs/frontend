import 'package:heliumapp/data/models/planner/grade_scale_band_model.dart';
import 'package:heliumapp/utils/course_exception_helpers.dart';

class CourseGroupRequestModel {
  final String title;
  final String startDate;
  final String endDate;
  final bool shownOnCalendar;

  final List<GradeScaleBandModel>? gradeScale;
  final int? gradeScaleTemplate;
  final List<DateTime> exceptions;

  CourseGroupRequestModel({
    required this.title,
    required this.startDate,
    required this.endDate,
    required this.shownOnCalendar,
    this.gradeScale,
    this.gradeScaleTemplate,
    this.exceptions = const [],
  });

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'start_date': startDate,
      'end_date': endDate,
      'shown_on_calendar': shownOnCalendar,
      'exceptions': CourseExceptionHelpers.formatExceptionsCsv(exceptions),
      if (gradeScale case final gradeScale?) 'grade_scale': gradeScale.map((band) => band.toJson()).toList(),
      if (gradeScaleTemplate != null) 'grade_scale_template': gradeScaleTemplate,
    };
  }
}
