import 'package:flutter/material.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/grade_helpers.dart';

class GradePointLabel extends StatelessWidget {
  final double? gradePoint;
  final double credits;
  final String? letterGrade;

  const GradePointLabel({super.key, required this.gradePoint, required this.credits, this.letterGrade});

  /// The label's text and tooltip for a class's [letterGrade] and [gradePoint], or null when it shows neither.
  static ({String text, String tooltip})? contentOf(
    AppLocalizations l10n, {
    required double? gradePoint,
    required double credits,
    String? letterGrade,
  }) {
    final showsGradePoint = gradePoint != null && credits > 0;
    final showsLetterGrade = letterGrade?.isNotEmpty ?? false;
    if (!showsGradePoint && !showsLetterGrade) {
      return null;
    }

    return (
      text: [
        if (showsLetterGrade) letterGrade!,
        if (showsGradePoint) l10n.gradePointValueLabel(GradeHelper.gradePointForDisplay(gradePoint)),
      ].join(' • '),
      tooltip: showsGradePoint
          ? (showsLetterGrade ? l10n.gradePointLetterAndPointTooltip : l10n.gradePointPointTooltip)
          : l10n.gradePointLetterTooltip,
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = contentOf(
      AppLocalizations.of(context),
      gradePoint: gradePoint,
      credits: credits,
      letterGrade: letterGrade,
    );
    if (content == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Tooltip(
        message: content.tooltip,
        child: Text(
          content.text,
          style: AppStyles.standardBodyText(
            context,
          ).copyWith(color: context.colorScheme.onSurface.withValues(alpha: AppStyles.mutedTextAlpha)),
        ),
      ),
    );
  }
}
