import 'package:flutter/material.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/features/courses/widgets/course_schedule_list.dart';
import 'package:heliumapp/presentation/features/settings/share_summary.dart';
import 'package:heliumapp/presentation/ui/components/course_card_detail.dart';
import 'package:heliumapp/presentation/ui/components/course_card_links.dart';
import 'package:heliumapp/presentation/ui/components/course_category_count.dart';
import 'package:heliumapp/presentation/ui/components/course_title_label.dart';
import 'package:heliumapp/presentation/ui/components/links_menu.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/date_time_helpers.dart';
import 'package:heliumapp/utils/grade_scale_constants.dart';

/// What a share link carries, laid out like a class card on the Classes
/// screen: the card a sharer sees in the Share dialog and a recipient sees
/// before adding it. [trailing] takes the title row's end, in place of a
/// class's email and website buttons.
class ShareSummaryCard extends StatelessWidget {
  final ShareSummary summary;
  final Widget? trailing;

  const ShareSummaryCard({super.key, required this.summary, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.containerContentInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: switch (summary) {
            final ClassShareSummary summary => _buildClass(context, summary),
            final GroupShareSummary summary => _buildGroup(context, summary),
          },
        ),
      ),
    );
  }

  List<Widget> _buildClass(BuildContext context, ClassShareSummary summary) {
    final l10n = AppLocalizations.of(context);

    return [
      Row(
        children: [
          Expanded(
            child: CourseTitleLabel(title: summary.title, color: summary.color),
          ),
          trailing ??
              CourseCardLinks(
                teacherEmail: summary.teacherEmail,
                links: LinksMenuItems(classWebsite: summary.website, classColor: summary.color),
              ),
        ],
      ),
      const SizedBox(height: 16),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (summary.teacherName.isNotEmpty) ...[
                  SelectableText(summary.teacherName, style: AppStyles.headingText(context)),
                  const SizedBox(height: 6),
                ],
                if (summary.isOnline)
                  CourseCardDetail(icon: Icons.language, text: l10n.plannerOnlineLabel, selectable: true)
                else if (summary.room.isNotEmpty)
                  CourseCardDetail(icon: Icons.pin_drop_outlined, text: summary.room, selectable: true),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (summary.categoryCount > 0)
                CourseCategoryCount(count: summary.categoryCount, hasWeightedGrading: summary.hasWeightedGrading),
              if (summary.credits > 0) ...[
                const SizedBox(height: 6),
                CourseCardDetail(
                  icon: Icons.school_outlined,
                  text: CourseCardDetail.formatCredits(context, summary.credits),
                ),
              ],
              if (summary.gradeScaleTemplate case final template?) ...[
                const SizedBox(height: 6),
                _buildGradeScale(context, template),
              ],
            ],
          ),
        ],
      ),
      const SizedBox(height: 12),
      const Divider(),
      const SizedBox(height: 12),
      _buildDatesAndCounts(context),
      CourseScheduleList(schedules: summary.schedules, color: summary.color),
    ];
  }

  List<Widget> _buildGroup(BuildContext context, GroupShareSummary summary) {
    return [
      Row(
        children: [
          Expanded(
            child: CourseTitleLabel(title: summary.title, color: context.colorScheme.primary, showIcon: false),
          ),
          ?trailing,
        ],
      ),
      if (summary.gradeScaleTemplate case final template?) ...[
        const SizedBox(height: 16),
        _buildGradeScale(context, template),
      ],
      const SizedBox(height: 12),
      const Divider(),
      const SizedBox(height: 12),
      _buildDatesAndCounts(context),
      if (summary.classes.isNotEmpty) ...[
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final course in summary.classes)
              CourseTitleLabel(title: course.title, color: course.color, compact: true),
          ],
        ),
      ],
    ];
  }

  Widget _buildGradeScale(BuildContext context, int template) {
    return CourseCardDetail(
      icon: Icons.table_rows_outlined,
      text: GradeScaleTemplate.labelFor(template),
      tooltip: AppLocalizations.of(context).coursesGradeScaleTooltip,
    );
  }

  Widget _buildDatesAndCounts(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: CourseCardDetail(
              icon: Icons.date_range_outlined,
              text: HeliumDateTime.formatDateRange(summary.startDate, summary.endDate),
              selectable: true,
            ),
          ),
        ),
        if (summary.assignmentCount > 0)
          CourseCardDetail(
            icon: AppConstants.assignmentIcon,
            text: '${summary.assignmentCount}',
            tooltip: l10n.categoryAssignmentsTooltip,
          ),
        if (summary.resourceCount > 0) ...[
          if (summary.assignmentCount > 0) const SizedBox(width: 12),
          CourseCardDetail(
            icon: Icons.book_outlined,
            text: '${summary.resourceCount}',
            tooltip: l10n.navResourcesLabel,
          ),
        ],
      ],
    );
  }
}
