// Grading math is also implemented in the backend at
// projects/platform/helium/planner/services/gradingservice.py (the source of
// truth for actual grades). This file operates on category aggregates the
// backend produces — it does NOT recompute course grades from raw homework.
// The "What Grade Do I Need?" inverse calculation lives in the backend
// (projects/platform/helium/planner/services/neededgradeservice.py, served at
// /planner/grades/needed/); only the "What Could I Get?" projection is here.
// If you change the weighted-grade math here, audit gradingservice.py for
// consistency. Both sides have their own test suites covering the math at
// their respective layers.

import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:heliumapp/config/locale_notifier.dart';
import 'package:heliumapp/data/models/planner/course_group_model.dart';
import 'package:heliumapp/data/models/planner/course_model.dart';
import 'package:heliumapp/data/models/planner/grade_category_model.dart';
import 'package:heliumapp/data/models/planner/grade_course_group_model.dart';
import 'package:heliumapp/data/models/planner/grade_course_model.dart';
import 'package:heliumapp/data/models/planner/grade_scale_band_model.dart';
import 'package:heliumapp/data/models/planner/homework_series_item_model.dart';
import 'package:heliumapp/utils/format_helpers.dart';
import 'package:heliumapp/utils/sort_helpers.dart';
import 'package:heliumapp/utils/grade_scale_constants.dart';
import 'package:heliumapp/utils/platform_limits.dart';

typedef GpaAcrossTermsPoint = ({String title, double? termGpa, double? cumulativeGpa});

enum PaceStatus { warmingUp, allDone, ahead, onTrack, behind }

class GradeHelper {
  /// Whether any of [categories] has a weight.
  static bool hasExplicitWeights(List<GradeCategoryModel> categories) => categories.any((cat) => cat.weight > 0);

  /// The top of a scale that tops out at [fullMarks]: [fullMarks], or [value] rounded up to a whole number when extra
  /// credit takes it above [fullMarks].
  static double extraCreditCeiling(double fullMarks, double value) =>
      value > fullMarks ? value.ceilToDouble() : fullMarks;

  /// The slider steps from 0 to [maxScore] for an assignment worth [pointsPossible]: whole points, or a fraction
  /// of one when that's what lands on full marks.
  static int scoreDivisions(double pointsPossible, double maxScore) {
    final stepsPerPoint = const [1, 2, 4, 10, 20].firstWhere(
      (steps) => (pointsPossible * steps - (pointsPossible * steps).round()).abs() < 1e-6,
      orElse: () => 100,
    );
    return (maxScore * stepsPerPoint).round().clamp(1, 1000);
  }

  /// The weighted categories with exactly one assignment left, which the Grade Calculator can solve for.
  static List<GradeCategoryModel> calculatorTargetCategories(List<GradeCategoryModel> categories) {
    final eligible = categories.where((cat) => cat.weight > 0 && cat.numHomework - cat.numHomeworkGraded == 1).toList();
    Sort.byGradeCategoryTitle(eligible);
    return eligible;
  }

  /// The grade calculator's starting goal: [desiredGrade] when given, else the class grade plus [boost], or, for a
  /// class with no grade yet, the term grade plus [boost]; null when neither has a grade.
  static double? defaultDesiredGrade({
    required double? desiredGrade,
    required double classGrade,
    required double? termGrade,
    required double boost,
  }) {
    if (desiredGrade != null) return desiredGrade.clamp(0, 100).toDouble();
    final baseline = classGrade >= 0 ? classGrade : termGrade;
    if (baseline == null || baseline < 0) return null;
    return (baseline + boost).clamp(0, 100).toDouble();
  }

  /// The grade calculator's starting term GPA goal: one [step] better than [termGpa] on [gradeScale], or, with no
  /// term GPA yet, the scale's best grade point; kept within the scale.
  static double defaultDesiredGpa({
    required double? termGpa,
    required List<GradeScaleBandModel> gradeScale,
    required double step,
  }) {
    final isHigherBetter = isHigherGradePointBetter(gradeScale);
    final minGpa = minGradePoint(gradeScale);
    final maxGpa = maxGradePoint(gradeScale);
    final oneStepBetter = termGpa == null
        ? (isHigherBetter ? maxGpa : minGpa)
        : (isHigherBetter ? termGpa + step : termGpa - step);
    return oneStepBetter.clamp(minGpa, maxGpa).toDouble();
  }

  static double minGradePoint(List<GradeScaleBandModel> gradeScale) =>
      gradeScale.map((band) => band.gradePoint).reduce(math.min);

  static double maxGradePoint(List<GradeScaleBandModel> gradeScale) =>
      gradeScale.map((band) => band.gradePoint).reduce(math.max);

  /// Whether the grade calculator can work in GPA for [course] in [courseGroup]: it needs the class's term, a grade
  /// scale and credits.
  static bool canCalculateGpa(GradeCourseModel course, GradeCourseGroupModel? courseGroup) =>
      courseGroup != null && course.gradeScale.isNotEmpty && course.credits > 0;

  /// The goal the Grade Calculator opens with from an at-risk class: the student's [atRiskThreshold] when the
  /// calculator has a category or assignment to solve for, otherwise null (its usual default).
  static double? atRiskCalculatorGoal(GradeCourseModel course, double atRiskThreshold) {
    final hasTarget = hasExplicitWeights(course.categories)
        ? calculatorTargetCategories(course.categories).isNotEmpty
        : course.ungradedAssignments.isNotEmpty;
    return hasTarget ? atRiskThreshold : null;
  }

  /// Identifies one occurrence: a repeating assignment's occurrences share their series [HomeworkSeriesItemModel.id].
  static (int, DateTime) projectionKey(HomeworkSeriesItemModel item) => (item.id, item.start);

  /// The starting score for each ungraded assignment in "What Could I Get?", keyed by [projectionKey], so an
  /// untouched projection equals the current grade: its category's average in a weighted class, otherwise the class
  /// grade, or 100 when there's no grade yet.
  static Map<(int, DateTime), double> defaultProjections({
    required List<GradeCategoryModel> categories,
    required List<HomeworkSeriesItemModel> ungradedAssignments,
    required double currentOverallGrade,
  }) {
    final hasWeightedGrading = hasExplicitWeights(categories);
    final classGrade = currentOverallGrade >= 0 ? currentOverallGrade : 100.0;
    final result = <(int, DateTime), double>{};
    for (final item in ungradedAssignments) {
      if ((item.pointsPossible ?? 0) <= 0) continue;
      final categoryAverage = hasWeightedGrading
          ? categories.firstWhereOrNull((c) => c.id == item.categoryId)?.overallGrade ?? -1.0
          : -1.0;
      result[projectionKey(item)] = categoryAverage >= 0 ? categoryAverage : classGrade;
    }
    return result;
  }

  /// Projects an overall grade given hypothetical scores for ungraded assignments.
  /// [projections] maps each occurrence's [projectionKey] to a hypothetical score as a percentage.
  ///
  /// Returns the projected grade as a percentage (0-100), or -1 when there is
  /// insufficient data to compute a result (no assignments, no weight).
  static double calculateProjectedGrade({
    required List<GradeCategoryModel> categories,
    required List<HomeworkSeriesItemModel> ungradedAssignments,
    required Map<(int, DateTime), double> projections,
    required double pointsEarned,
    required double pointsPossible,
  }) {
    final hasWeightedGrading = categories.any((c) => c.weight > 0);
    return hasWeightedGrading
        ? _projectedWeighted(categories, ungradedAssignments, projections)
        : _projectedPoints(ungradedAssignments, projections, pointsEarned, pointsPossible);
  }

  static double _projectedWeighted(
    List<GradeCategoryModel> categories,
    List<HomeworkSeriesItemModel> ungradedAssignments,
    Map<(int, DateTime), double> projections,
  ) {
    double totalContribution = 0.0;
    double totalWeight = 0.0;

    for (final category in categories) {
      if (category.weight <= 0) continue;

      final catUngraded = ungradedAssignments.where((item) => item.categoryId == category.id).toList();
      final totalUngradedPossible = catUngraded.fold(0.0, (sum, item) => sum + (item.pointsPossible ?? 0));

      final hasActualGrade = category.overallGrade >= 0 && category.numHomeworkGraded > 0;

      final double categoryGrade;

      if (catUngraded.isEmpty) {
        if (!hasActualGrade) continue;
        categoryGrade = category.overallGrade;
      } else {
        final earnedFromUngraded = catUngraded.fold(
          0.0,
          (sum, item) => sum + (projections[projectionKey(item)] ?? 0) / 100.0 * (item.pointsPossible ?? 0),
        );

        if (hasActualGrade) {
          final totalPossible = category.pointsPossible + totalUngradedPossible;
          categoryGrade = totalPossible > 0 ? (category.pointsEarned + earnedFromUngraded) / totalPossible * 100 : 0;
        } else {
          categoryGrade = totalUngradedPossible > 0 ? earnedFromUngraded / totalUngradedPossible * 100 : 0;
        }
      }

      totalContribution += categoryGrade * category.weight / 100.0;
      totalWeight += category.weight;
    }

    return totalWeight > 0 ? totalContribution / totalWeight * 100 : -1;
  }

  static double _projectedPoints(
    List<HomeworkSeriesItemModel> ungradedAssignments,
    Map<(int, DateTime), double> projections,
    double pointsEarned,
    double pointsPossible,
  ) {
    double totalEarned = pointsEarned;
    double totalPossible = pointsPossible;

    for (final item in ungradedAssignments) {
      final pp = item.pointsPossible ?? 0;
      if (pp <= 0) continue;
      totalEarned += (projections[projectionKey(item)] ?? 0) / 100.0 * pp;
      totalPossible += pp;
    }

    return totalPossible > 0 ? totalEarned / totalPossible * 100 : -1;
  }

  /// Normalizes each side of the `/` on its own, so both read as decimals.
  static String normalizeFraction(String text) => text.split('/').map(HeliumNumber.normalize).join('/');

  /// Whether [grade] marks an assignment ungraded: a numerator of -1 over points possible above 0 (`-1/100`, or
  /// `-1/150` for one worth 150 points).
  static bool isUngraded(String? grade) {
    final parts = grade?.split('/');
    if (parts == null || parts.length != 2) return false;
    final pointsPossible = HeliumNumber.parse(parts[1]);
    return HeliumNumber.parse(parts[0]) == -1 && pointsPossible != null && pointsPossible > 0;
  }

  /// The grade the assignment editor saves for [enteredText]: the entered grade, or with none, [existingGrade] when it
  /// already marks the assignment ungraded, otherwise the ungraded marker `-1/100`.
  static String gradeToSave(String enteredText, {String? existingGrade}) {
    final grade = normalizeFraction(enteredText);
    if (grade.isNotEmpty) return grade;
    return isUngraded(existingGrade) ? existingGrade! : '-1/100';
  }

  /// The points possible in [grade], a graded or ungraded fraction, or 100 when it has none.
  static double pointsPossibleOf(String? grade) {
    final parts = grade?.split('/');
    final pointsPossible = parts != null && parts.length == 2 ? HeliumNumber.parse(parts[1]) : null;
    return pointsPossible != null && pointsPossible > 0 ? pointsPossible : 100;
  }

  /// The marker for an ungraded assignment worth [pointsPossible].
  static String ungradedOutOf(double pointsPossible) => '-1/${HeliumNumber.canonical(pointsPossible)}';

  /// Rewrites an entered grade as an explicit `x/y` fraction: a bare number is points out of [pointsPossible], and a
  /// percentage is that share of them. Empty when it would divide by 0.
  static String expandGrade(String text, {required double pointsPossible}) {
    var value = normalizeFraction(text);
    if (value.isEmpty) return value;

    final isPercent = value.endsWith('%');
    if (isPercent) value = value.substring(0, value.length - 1);
    if (!value.contains('/')) {
      final percent = isPercent ? HeliumNumber.parse(value) : null;
      if (percent != null) value = HeliumNumber.canonical(percent * pointsPossible / 100);
      value += '/${HeliumNumber.canonical(pointsPossible)}';
    }

    final split = value.split('/');
    if (double.tryParse(split[1]) != 0) return value;
    return double.tryParse(split[0]) == 0 ? '0/${HeliumNumber.canonical(pointsPossible)}' : '';
  }

  static String pointsForDisplay(double points) => HeliumNumber.format(points, fractionDigits: 2, trimZeros: true);

  static String? validateGrade(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    final l10n = LocaleNotifier().localizations;
    final percent = parseGrade(text.trim());
    if (percent == null || !percent.isFinite || percent.abs() > PlatformLimits.maxGradePercent) {
      return l10n.plannerItemGradeInvalidError;
    }
    return null;
  }

  /// Parses a grade value from various formats (strings like "X/Y", numbers, etc.)
  /// Returns the grade as a percentage (0-100) or null if invalid/not graded
  static double? parseGrade(dynamic grade) {
    if (grade == null || grade == '' || (grade is String && isUngraded(grade)) || grade == -1.0) {
      return null;
    }

    if (grade is String) {
      try {
        final split = grade.split('/');
        if (split.length == 2) {
          final pointsPossible = HeliumNumber.parse(split[1])!;
          if (pointsPossible <= 0) return null;
          return (HeliumNumber.parse(split[0])! / pointsPossible) * 100;
        }
        return null;
      } catch (e) {
        return null;
      }
    } else if (grade is num) {
      return grade.toDouble();
    }

    return null;
  }

  /// Formats a grade value for display as a percentage
  /// Returns 'N/A' or blank if the grade is null/invalid
  static String gradeForDisplay(dynamic grade, [bool showNaAsBlank = false]) {
    final gradeValue = parseGrade(grade);

    if (gradeValue == null) {
      return showNaAsBlank ? '' : LocaleNotifier().localizations.gradeNotAvailableLabel;
    }

    return HeliumNumber.formatPercent(gradeValue, fractionDigits: 2);
  }

  /// The presets a class in a group graded on [groupScale] can use: those whose
  /// every grade (grade point and label) [groupScale] also awards. Mirrors
  /// `gradeutils.compatible_presets` on the platform.
  static List<int> compatiblePresets(List<GradeScaleBandModel> groupScale) {
    if (groupScale.isEmpty) return const [];
    final awarded = _gradesAwarded(groupScale);
    return [
      for (final MapEntry(key: template, value: scale) in GradeScaleTemplate.scales.entries)
        if (template != GradeScaleTemplate.none && awarded.containsAll(_gradesAwarded(scale))) template,
    ];
  }

  /// The name of the grade scale [course] is graded on: its own (Custom when
  /// that matches no preset), else [group]'s (likewise), or null when the
  /// group has none.
  static String? gradeScaleLabelFor(CourseModel course, CourseGroupModel? group) {
    if (group == null || group.gradeScale.isEmpty) return null;
    if (course.hasCustomGradeScale) return GradeScaleTemplate.labelFor(GradeScaleTemplate.custom);
    return GradeScaleTemplate.labelFor(
      course.gradeScaleTemplate ?? group.gradeScaleTemplate ?? GradeScaleTemplate.custom,
    );
  }

  /// Whether a class graded on [courseScale] fits a group graded on
  /// [groupScale]: every grade (grade point and label) it awards, the group's
  /// scale awards too.
  /// Mirrors `gradeutils.is_compatible_grade_scale` on the platform.
  static bool isCompatibleGradeScale(List<GradeScaleBandModel> courseScale, List<GradeScaleBandModel> groupScale) =>
      courseScale.isNotEmpty &&
      groupScale.isNotEmpty &&
      _gradesAwarded(groupScale).containsAll(_gradesAwarded(courseScale));

  static Set<(double, String)> _gradesAwarded(List<GradeScaleBandModel> scale) => {
    for (final band in scale) ((band.gradePoint * 100).round() / 100, band.label),
  };

  /// The band [grade] falls in on [gradeScale]: the last band whose
  /// `minGrade` the grade reaches as displayed (two places), so a grade above
  /// 100 falls in the top band. Null when [grade] is ungraded (null or
  /// negative) or there is no scale.
  static GradeScaleBandModel? gradeBandFor(double? grade, List<GradeScaleBandModel> gradeScale) {
    if (grade == null || grade < 0 || gradeScale.isEmpty) return null;

    final displayed = displayedGrade(grade);
    var gradeBand = gradeScale.first;
    for (final band in gradeScale) {
      if (displayed < band.minGrade) break;
      gradeBand = band;
    }
    return gradeBand;
  }

  /// Mirrors `gradingservice.grade_point_for` on the platform.
  static double? gradePointFor(double? grade, List<GradeScaleBandModel> gradeScale) =>
      gradeBandFor(grade, gradeScale)?.gradePoint;

  /// The credit-weighted mean grade point of [classes] that have a grade point
  /// and credits, or null when none do. Mirrors `gradingservice.gpa_for` on
  /// the platform.
  static double? gpaFor(Iterable<({double credits, double? gradePoint})> classes) {
    final credited = classes.where((c) => c.gradePoint != null && c.credits > 0);
    if (credited.isEmpty) return null;

    final points = credited.fold<double>(0, (sum, c) => sum + c.credits * c.gradePoint!);
    final credits = credited.fold<double>(0, (sum, c) => sum + c.credits);
    return double.parse((points / credits).toStringAsFixed(4));
  }

  /// A Prior point when there are prior credits, then one point per term that
  /// counts toward the cumulative GPA, in [courseGroups]' order, with the
  /// cumulative GPA through it. A term with no GPA yet is an empty slot, or is
  /// left out with [onlyTermsWithGpa].
  static List<GpaAcrossTermsPoint> gpaAcrossTerms(
    List<GradeCourseGroupModel> courseGroups, {
    required double priorCredits,
    required double priorGpa,
    required bool onlyTermsWithGpa,
  }) {
    final pooledGroups = courseGroups.where((group) => group.inCumulativeGpa);

    final classes = <({double credits, double? gradePoint})>[(credits: priorCredits, gradePoint: priorGpa)];
    final points = <GpaAcrossTermsPoint>[
      if (priorCredits > 0)
        (title: LocaleNotifier().localizations.gradesPriorCreditsPoint, termGpa: null, cumulativeGpa: gpaFor(classes)),
    ];
    for (final group in pooledGroups) {
      classes.addAll([for (final course in group.courses) (credits: course.credits, gradePoint: course.gradePoint)]);
      if (group.gpa != null) {
        points.add((title: group.title, termGpa: group.gpa, cumulativeGpa: gpaFor(classes)));
      } else if (!onlyTermsWithGpa) {
        points.add((title: group.title, termGpa: null, cumulativeGpa: null));
      }
    }
    return points;
  }

  /// Whether a higher grade point is better on [gradeScale].
  static bool isHigherGradePointBetter(List<GradeScaleBandModel> gradeScale) =>
      gradeScale.isEmpty || gradeScale.last.gradePoint >= gradeScale.first.gradePoint;

  static double _roundHalfUp(double value, int places) {
    var text = value.abs().toString();
    if (text.contains('e')) text = value.abs().toStringAsFixed(20);
    final parts = text.split('.');
    final fraction = (parts.length > 1 ? parts[1] : '').padRight(places + 1, '0');
    var digits = BigInt.parse('${parts[0]}${fraction.substring(0, places)}');
    if (fraction.codeUnitAt(places) >= 0x35) digits += BigInt.one;
    final rounded = digits.toDouble() / math.pow(10, places);
    return value < 0 ? -rounded : rounded;
  }

  static double displayedGrade(double grade) => _roundHalfUp(_roundHalfUp(grade, 4), 2);

  static double displayedGpa(double gpa) => _roundHalfUp(gpa, 2);

  static String gradePointForDisplay(double gradePoint) => HeliumNumber.format(gradePoint, fractionDigits: 2);

  static String? gpaChangeForDisplay(double? current, double projected) {
    if (current == null) return null;
    final change = displayedGpa(projected) - displayedGpa(current);
    if (change == 0) return null;
    final amount = gradePointForDisplay(change.abs());
    return change > 0 ? '+$amount' : '-$amount';
  }

  static String minGradeForDisplay(double minGrade) => '${HeliumNumber.formatPercent(minGrade, trimZeros: true)}+';

  /// Formats a percentage value for display (e.g., category weights)
  /// Optionally shows 'N/A' for zero values
  static String percentForDisplay(String value, bool? zeroAsNa) {
    try {
      final percentage = double.parse(value);
      if (percentage == 0 && zeroAsNa != null && zeroAsNa) {
        return LocaleNotifier().localizations.gradeNotAvailableLabel;
      }
      return HeliumNumber.formatPercent(percentage, fractionDigits: 2, trimZeros: true);
    } catch (e) {
      return LocaleNotifier().localizations.gradeNotAvailableLabel;
    }
  }

  static Map<int, int> largestRemainderPercents(List<GradeCategoryModel> categories, double total) {
    final gradedCats = categories.where((c) => c.gradeByWeight != null && c.gradeByWeight! > 0).toList();
    final rawValues = gradedCats.map((c) => c.gradeByWeight! / total * 100).toList();
    final floors = rawValues.map((v) => v.floor()).toList();
    final remainder = 100 - floors.reduce((a, b) => a + b);
    final indices = List.generate(gradedCats.length, (i) => i)
      ..sort((a, b) => (rawValues[b] - floors[b]).compareTo(rawValues[a] - floors[a]));
    for (int i = 0; i < remainder; i++) {
      floors[indices[i]]++;
    }
    return {for (int i = 0; i < gradedCats.length; i++) gradedCats[i].id: floors[i]};
  }

  static bool hasGrade(GradeCourseModel course) => GradeHelper.parseGrade(course.overallGrade) != null;

  static bool isAtRisk(GradeCourseModel course, double atRiskThreshold) =>
      course.numHomeworkGraded > 0 && hasGrade(course) && displayedGrade(course.overallGrade) < atRiskThreshold;

  /// For [grade] as displayed: 1 at or above the at-risk threshold plus the
  /// on-track tolerance, 2 below that, 3 below the at-risk threshold.
  static int gradeUrgency(double grade, double atRiskThreshold, double onTrackTolerance) =>
      displayedGrade(grade) >= atRiskThreshold + onTrackTolerance
      ? 1
      : displayedGrade(grade) >= atRiskThreshold
      ? 2
      : 3;

  static int completionPercent(int numHomework, int numHomeworkCompleted) =>
      numHomework > 0 ? (numHomeworkCompleted / numHomework * 100).round() : 0;

  static PaceStatus paceStatus({
    required int numHomework,
    required int numHomeworkCompleted,
    required int timePercent,
    required double onTrackTolerance,
  }) {
    final completion = completionPercent(numHomework, numHomeworkCompleted);
    if (numHomework == 0 || (timePercent == 0 && completion == 0)) return PaceStatus.warmingUp;
    if (numHomeworkCompleted >= numHomework) return PaceStatus.allDone;
    final difference = completion - timePercent;
    if (difference > onTrackTolerance) return PaceStatus.ahead;
    if (difference >= -onTrackTolerance) return PaceStatus.onTrack;
    return PaceStatus.behind;
  }

  /// The letter range of a grade scale's bands (ordered lowest first), like
  /// "A+ to F", or null for a scale without letters.
  static String? gradeScaleSummary(List<GradeScaleBandModel> bands) {
    if (bands.isEmpty || bands.last.label.isEmpty) return null;
    return LocaleNotifier().localizations.gradeScaleLetterRange(bands.last.label, bands.first.label);
  }

  static String? gpaHint(
    GradeCourseGroupModel selectedGroup,
    List<GradeCourseGroupModel> grades, {
    required double priorCredits,
    required double priorGpa,
  }) {
    final withoutCredits = selectedGroup.courses.where((c) => c.gradePoint != null && c.credits <= 0).length;
    final hints = <String>[];
    if (withoutCredits > 0) {
      hints.add(LocaleNotifier().localizations.gradesClassesWithoutCreditsHint(withoutCredits));
    }
    if (!selectedGroup.exampleSchedule && !selectedGroup.inCumulativeGpa && grades.any((g) => g.inCumulativeGpa)) {
      hints.add(LocaleNotifier().localizations.gradesScaleDiffersHint);
    }
    if (priorCredits > 0) {
      hints.add(
        LocaleNotifier().localizations.gradesPriorCreditsHint(
          priorCredits,
          HeliumNumber.format(priorCredits, trimZeros: true),
          gradePointForDisplay(priorGpa),
        ),
      );
    }
    return hints.isEmpty ? null : hints.join('\n\n');
  }
}
