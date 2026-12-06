import 'package:flutter/material.dart';
import 'package:heliumapp/data/models/planner/course_schedule_model.dart';
import 'package:heliumapp/presentation/features/courses/widgets/schedule_summary.dart';
import 'package:heliumapp/utils/color_helpers.dart';
import 'package:heliumapp/utils/sort_helpers.dart';

/// A class card's meeting times: one tinted [ScheduleSummary] per schedule
/// that has any, led by its gap, or nothing when none does.
class CourseScheduleList extends StatelessWidget {
  final List<CourseScheduleModel> schedules;
  final Color color;

  const CourseScheduleList({super.key, required this.schedules, required this.color});

  @override
  Widget build(BuildContext context) {
    final shown = Sort.courseSchedulesForDisplay(
      schedules
          .where((schedule) => schedule.daysOfWeek != '0000000' || schedule.isRotating)
          .where((schedule) => schedule.groupsByTime().isNotEmpty)
          .toList(),
    );
    if (shown.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(children: [for (final schedule in shown) _buildContainer(context, schedule)]),
    );
  }

  Widget _buildContainer(BuildContext context, CourseScheduleModel schedule) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BadgeColors.background(context, color),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: BadgeColors.border(context, color)),
      ),
      child: ScheduleSummary(schedule: schedule, color: color, selectable: true),
    );
  }
}
