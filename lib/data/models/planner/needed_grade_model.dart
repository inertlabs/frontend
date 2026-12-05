import 'package:heliumapp/data/models/planner/grade_scale_band_model.dart';
import 'package:heliumapp/utils/unknown_enum_value.dart';

/// Outcome of a "What Do I Need?" calculation.
enum NeededGradeState {
  achievable,
  aboveTarget,
  unachievable,
  targetCategoryHasNoWeight,
  gpaUnreachable,
  unknown;

  static NeededGradeState fromJson(String value) {
    switch (value) {
      case 'achievable':
        return NeededGradeState.achievable;
      case 'above_target':
        return NeededGradeState.aboveTarget;
      case 'unachievable':
        return NeededGradeState.unachievable;
      case 'target_category_has_no_weight':
        return NeededGradeState.targetCategoryHasNoWeight;
      case 'gpa_unreachable':
        return NeededGradeState.gpaUnreachable;
      default:
        UnknownEnumValue.report('needed_grade.state', value);
        return NeededGradeState.unknown;
    }
  }
}

class NeededGradeAssignmentModel {
  final int id;
  final String title;
  final double pointsPossible;
  final double neededPoints;

  NeededGradeAssignmentModel({
    required this.id,
    required this.title,
    required this.pointsPossible,
    required this.neededPoints,
  });

  factory NeededGradeAssignmentModel.fromJson(Map<String, dynamic> json) {
    return NeededGradeAssignmentModel(
      id: json['id'],
      title: json['title'],
      pointsPossible: (json['points_possible'] as num).toDouble(),
      neededPoints: (json['needed_points'] as num).toDouble(),
    );
  }
}

/// The score a class needs to reach a desired grade: on [assignment] when
/// there is one, otherwise as the average of the category solved for.
class NeededGradeModel {
  final NeededGradeState state;
  final double neededGrade;
  final bool weighted;
  final NeededGradeAssignmentModel? assignment;
  final GradeScaleBandModel? gradeBand;

  NeededGradeModel({
    required this.state,
    required this.neededGrade,
    required this.weighted,
    this.assignment,
    this.gradeBand,
  });

  bool get isAchievable =>
      state == NeededGradeState.achievable ||
      state == NeededGradeState.aboveTarget;

  factory NeededGradeModel.fromJson(Map<String, dynamic> json) {
    return NeededGradeModel(
      state: NeededGradeState.fromJson(json['state']),
      neededGrade: (json['needed_grade'] as num).toDouble(),
      weighted: json['weighted'],
      assignment: json['assignment'] == null
          ? null
          : NeededGradeAssignmentModel.fromJson(
              json['assignment'] as Map<String, dynamic>,
            ),
      gradeBand: json['grade_band'] == null
          ? null
          : GradeScaleBandModel.fromJson(
              json['grade_band'] as Map<String, dynamic>,
            ),
    );
  }
}
