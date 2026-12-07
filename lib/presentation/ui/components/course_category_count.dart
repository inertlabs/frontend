import 'package:flutter/material.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/ui/components/course_card_detail.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/responsive_helpers.dart';

class CourseCategoryCount extends StatelessWidget {
  final int count;
  final bool hasWeightedGrading;

  const CourseCategoryCount({super.key, required this.count, required this.hasWeightedGrading});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CourseCardDetail(icon: Icons.category_outlined, text: l10n.coursesCategoryCount(count)),
        if (hasWeightedGrading) ...[
          const SizedBox(width: 6),
          Tooltip(
            message: l10n.coursesWeightedGradingTooltip,
            child: Icon(
              Icons.balance,
              size: Responsive.getIconSize(context, mobile: 14, tablet: 16, desktop: 16),
              color: context.colorScheme.onSurface.withValues(alpha: AppStyles.mutedIconAlpha),
            ),
          ),
        ],
      ],
    );
  }
}
