import 'package:heliumapp/data/models/planner/grade_scale_band_model.dart';
import 'package:heliumapp/data/models/planner/needed_grade_model.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/features/grades/dialogs/grade_calculator_gpa.dart';
import 'package:heliumapp/utils/format_helpers.dart';
import 'package:heliumapp/utils/grade_helpers.dart';

/// The "What Do I Need?" calculator's result messages.
class GradeCalculatorMessages {
  final AppLocalizations _l10n;

  const GradeCalculatorMessages(this._l10n);

  static String get zeroScore => HeliumNumber.formatPercent(0, fractionDigits: 0);

  /// The result of a class grade calculation solved on [assignment], for a [desiredGrade] percent.
  String assignmentResult(
    NeededGradeModel result,
    NeededGradeAssignmentModel assignment, {
    required double desiredGrade,
  }) {
    final desiredGradeText = HeliumNumber.formatPercent(desiredGrade, fractionDigits: 1, trimZeros: true);
    final score = _scoreText(result.neededGrade, assignment);

    switch (result.state) {
      case NeededGradeState.aboveTarget:
        return _l10n.gradeCalculatorAssignmentAboveTargetMessage(desiredGradeText, zeroScore, assignment.title);
      case NeededGradeState.unachievable:
        return _l10n.gradeCalculatorAssignmentUnachievableMessage(score, assignment.title, desiredGradeText);
      case NeededGradeState.achievable:
        return _l10n.gradeCalculatorAssignmentAchievableMessage(score, assignment.title, desiredGradeText);
      case NeededGradeState.targetCategoryHasNoWeight:
      case NeededGradeState.gpaUnreachable:
      case NeededGradeState.unknown:
        throw StateError('Assignment result reached state ${result.state}');
    }
  }

  /// The result of a term GPA calculation that needs [band] in the class, for a [desiredGpa]; the target is the
  /// result's assignment, or [categoryTitle] when it was solved on a category.
  String gpaResult(
    NeededGradeModel result,
    GradeScaleBandModel band, {
    required double desiredGpa,
    required GradeCalculatorGpa gpa,
    required String categoryTitle,
  }) {
    final desiredGpaText = GradeHelper.gradePointForDisplay(desiredGpa);
    final from = GradeHelper.minGradeForDisplay(band.minGrade);
    final bandText = band.label.isEmpty
        ? _l10n.gradeCalculatorBandWithPoint(from, GradeHelper.gradePointForDisplay(band.gradePoint))
        : _l10n.gradeCalculatorBandWithLetter(band.label, from);
    final score = _scoreText(result.neededGrade, result.assignment);
    final target = result.assignment?.title ?? categoryTitle;
    final bandGpa = GradeHelper.gradePointForDisplay(gpa.termGpaWith(band.gradePoint)!);

    switch (result.state) {
      case NeededGradeState.achievable:
        return _l10n.gradeCalculatorGpaAchievableMessage(score, target, bandText, bandGpa);
      case NeededGradeState.aboveTarget:
        return _l10n.gradeCalculatorGpaAboveTargetMessage(desiredGpaText, zeroScore, target);
      case NeededGradeState.unachievable:
        return _l10n.gradeCalculatorGpaUnachievableMessage(score, target, bandText, bandGpa);
      case NeededGradeState.gpaUnreachable:
        return _l10n.gradeCalculatorGpaUnreachableMessage(bandText, desiredGpaText);
      case NeededGradeState.targetCategoryHasNoWeight:
      case NeededGradeState.unknown:
        throw StateError('A GPA result reached state ${result.state}');
    }
  }

  String _scoreText(double neededGrade, NeededGradeAssignmentModel? assignment) {
    final score = HeliumNumber.formatPercent(neededGrade, fractionDigits: 1);
    if (assignment == null || assignment.pointsPossible == 100) return score;
    return _l10n.gradeCalculatorScoreWithPoints(
      score,
      _l10n.gradeCalculatorPointsOfLabel(
        HeliumNumber.format(assignment.neededPoints, fractionDigits: 1, trimZeros: true),
        HeliumNumber.format(assignment.pointsPossible, fractionDigits: 1, trimZeros: true),
      ),
    );
  }
}
