import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:heliumapp/config/analytics_event.dart';
import 'package:heliumapp/core/helium_exception.dart';
import 'package:heliumapp/data/models/dropdown_item_model.dart';
import 'package:heliumapp/data/models/planner/grade_category_model.dart';
import 'package:heliumapp/data/models/planner/homework_series_item_model.dart';
import 'package:heliumapp/data/models/planner/needed_grade_model.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/features/grades/bloc/grade_bloc.dart';
import 'package:heliumapp/presentation/features/grades/bloc/grade_event.dart';
import 'package:heliumapp/presentation/features/grades/bloc/grade_state.dart';
import 'package:heliumapp/presentation/features/grades/dialogs/grade_calculator_gpa.dart';
import 'package:heliumapp/presentation/features/grades/dialogs/grade_calculator_messages.dart';
import 'package:heliumapp/presentation/ui/feedback/empty_card.dart';
import 'package:heliumapp/presentation/ui/feedback/error_container.dart';
import 'package:heliumapp/presentation/ui/components/helium_dropdown.dart';
import 'package:heliumapp/presentation/ui/components/helium_elevated_button.dart';
import 'package:heliumapp/presentation/ui/components/spinner_field.dart';
import 'package:heliumapp/presentation/ui/feedback/success_container.dart';
import 'package:heliumapp/presentation/ui/feedback/warning_container.dart';
import 'package:heliumapp/presentation/ui/layout/reveal_on_mount.dart';
import 'package:heliumapp/utils/format_helpers.dart';
import 'package:heliumapp/utils/grade_helpers.dart';
import 'package:heliumapp/core/analytics_service.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:heliumapp/utils/app_globals.dart';

/// "What Do I Need?" calculator tab content.
///
/// Calculates the score needed in one remaining category assignment (weighted
/// classes) or on one remaining assignment (points-based classes) to hit a
/// desired overall grade, or, in GPA [mode], a desired term GPA. Lives inside
/// [GradeCalculatorContainer] as tab 1.
class GradeCalculatorDialog extends StatefulWidget {
  final int courseId;
  final List<GradeCategoryModel> categories;
  final double currentOverallGrade;
  final double? termGrade;
  final Color courseColor;
  final double defaultDesiredGradeBoost;
  final double? desiredGrade;
  final List<HomeworkSeriesItemModel> ungradedAssignments;
  final GradeCalculatorMode mode;
  final GradeCalculatorGpa? gpa;
  final String? termWeek;

  const GradeCalculatorDialog({
    super.key,
    required this.courseId,
    required this.categories,
    required this.ungradedAssignments,
    required this.currentOverallGrade,
    this.termGrade,
    required this.courseColor,
    this.defaultDesiredGradeBoost = 5.0,
    this.desiredGrade,
    this.mode = GradeCalculatorMode.classGrade,
    this.gpa,
    this.termWeek,
  });

  /// Whether a needed-grade answer for [answered] is the calculation entered now: [courseId], [targetId], and
  /// [desiredText] as a GPA when [isGpaMode], otherwise as a grade.
  static bool answersEntered(
    ({int courseId, int targetId, double? desiredGrade, double? desiredGpa}) answered, {
    required int courseId,
    required int? targetId,
    required bool isGpaMode,
    required String desiredText,
  }) =>
      answered.courseId == courseId &&
      answered.targetId == targetId &&
      (answered.desiredGpa != null) == isGpaMode &&
      (answered.desiredGpa ?? answered.desiredGrade) == HeliumNumber.parse(desiredText);

  @override
  State<GradeCalculatorDialog> createState() => _GradeCalculatorDialogState();
}

class _GradeCalculatorDialogState extends State<GradeCalculatorDialog> {
  static const _gpaStep = 0.1;

  int? _selectedTargetId;
  bool _useLogged = false;
  final TextEditingController _desiredGradeController = TextEditingController();
  NeededGradeModel? _result;
  String? _validationErrorMessage;
  bool _isCalculating = false;

  bool get _hasExplicitWeights => GradeHelper.hasExplicitWeights(widget.categories);

  List<GradeCategoryModel> get _eligibleTargetCategories => GradeHelper.calculatorTargetCategories(widget.categories);

  List<HomeworkSeriesItemModel> get _eligibleTargetAssignments {
    final seenIds = <int>{};
    return [
      for (final item in widget.ungradedAssignments)
        if (seenIds.add(item.id)) item,
    ];
  }

  List<int> get _eligibleTargetIds => _hasExplicitWeights
      ? _eligibleTargetCategories.map((category) => category.id).toList()
      : _eligibleTargetAssignments.map((item) => item.id).toList();

  bool get _isGpaMode => widget.mode == GradeCalculatorMode.termGpa;

  double get _minGpa => GradeHelper.minGradePoint(widget.gpa!.gradeScale);

  double get _maxGpa => GradeHelper.maxGradePoint(widget.gpa!.gradeScale);

  @override
  void initState() {
    super.initState();
    _desiredGradeController.text = _defaultDesired();
    if (_eligibleTargetIds.isNotEmpty) {
      _selectedTargetId = _eligibleTargetIds.first;
    }
  }

  @override
  void didUpdateWidget(GradeCalculatorDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode) {
      _desiredGradeController.text = _defaultDesired();
      _clearResult();
    }
  }

  String _defaultDesired() {
    if (_isGpaMode) {
      final goal = GradeHelper.defaultDesiredGpa(
        termGpa: widget.gpa!.termGpa,
        gradeScale: widget.gpa!.gradeScale,
        step: _gpaStep,
      );
      return HeliumNumber.format(goal, fractionDigits: 2);
    }
    final goal = GradeHelper.defaultDesiredGrade(
      desiredGrade: widget.desiredGrade,
      classGrade: widget.currentOverallGrade,
      termGrade: widget.termGrade,
      boost: widget.defaultDesiredGradeBoost,
    );
    return goal == null ? '' : HeliumNumber.format(goal, fractionDigits: 1);
  }

  @override
  void dispose() {
    _desiredGradeController.dispose();
    super.dispose();
  }

  void _calculate() {
    if (_selectedTargetId == null) {
      setState(() {
        _result = null;
        _validationErrorMessage = _hasExplicitWeights
            ? AppLocalizations.of(context).gradeCalculatorSelectCategoryError
            : AppLocalizations.of(context).gradeCalculatorSelectAssignmentError;
      });
      return;
    }

    final desired = HeliumNumber.parse(_desiredGradeController.text);
    if (_isGpaMode) {
      if (desired == null || desired < _minGpa || desired > _maxGpa) {
        setState(() {
          _result = null;
          _validationErrorMessage = AppLocalizations.of(context).gradeCalculatorInvalidGpaError(
            GradeHelper.gradePointForDisplay(_minGpa),
            GradeHelper.gradePointForDisplay(_maxGpa),
          );
        });
        return;
      }
    } else if (desired == null || desired < 0 || desired > 100) {
      setState(() {
        _result = null;
        _validationErrorMessage = AppLocalizations.of(context).gradeCalculatorInvalidGradeError;
      });
      return;
    }

    if (!_useLogged) {
      _useLogged = true;
      unawaited(
        AnalyticsService().logEvent(
          name: AnalyticsEvent.gradeCalculatorUse,
          parameters: {
            'category': AnalyticsCategory.featureInteraction.value,
            'tab': GradeCalculatorTab.whatDoINeed.name,
            'mode': widget.mode.name,
            'term_week': ?widget.termWeek,
          },
        ),
      );
    }
    setState(() => _isCalculating = true);
    context.read<GradeBloc>().add(
      CalculateNeededGradeEvent(
        courseId: widget.courseId,
        targetId: _selectedTargetId!,
        desiredGrade: _isGpaMode ? null : desired,
        desiredGpa: _isGpaMode ? desired : null,
      ),
    );
  }

  void _onGradeState(BuildContext context, GradeState state) {
    if (state is NeededGradeCalculated &&
        _isCurrentCalculation(state.courseId, state.targetId, state.desiredGrade, state.desiredGpa)) {
      setState(() {
        _result = state.result;
        _validationErrorMessage = null;
        _isCalculating = false;
      });
    } else if (state is NeededGradeError &&
        _isCurrentCalculation(state.courseId, state.targetId, state.desiredGrade, state.desiredGpa)) {
      setState(() {
        _result = null;
        _validationErrorMessage = state.message;
        _isCalculating = false;
      });
    }
  }

  bool _isCurrentCalculation(int courseId, int targetId, double? desiredGrade, double? desiredGpa) =>
      _isCalculating &&
      GradeCalculatorDialog.answersEntered(
        (courseId: courseId, targetId: targetId, desiredGrade: desiredGrade, desiredGpa: desiredGpa),
        courseId: widget.courseId,
        targetId: _selectedTargetId,
        isGpaMode: _isGpaMode,
        desiredText: _desiredGradeController.text,
      );

  void _clearResult() {
    _result = null;
    _validationErrorMessage = null;
    _isCalculating = false;
  }

  bool _isWeightError(NeededGradeModel result) => result.state == NeededGradeState.targetCategoryHasNoWeight;

  String _resultMessage(NeededGradeModel result) {
    final desired = HeliumNumber.parse(_desiredGradeController.text) ?? 0;
    final messages = GradeCalculatorMessages(AppLocalizations.of(context));
    if (result.gradeBand != null && !_isWeightError(result)) {
      return messages.gpaResult(
        result,
        result.gradeBand!,
        desiredGpa: desired,
        gpa: widget.gpa!,
        categoryTitle: _selectedCategoryTitle,
      );
    }
    if (result.assignment != null && !_isWeightError(result)) {
      return messages.assignmentResult(result, result.assignment!, desiredGrade: desired);
    }

    final desiredGrade = HeliumNumber.formatPercent(desired, fractionDigits: 1, trimZeros: true);
    final score = HeliumNumber.formatPercent(result.neededGrade, fractionDigits: 1);
    final targetCategoryTitle = _selectedCategoryTitle;

    switch (result.state) {
      case NeededGradeState.targetCategoryHasNoWeight:
        // It should be impossible to reach this state
        AnalyticsService().logEvent(
          name: AnalyticsEvent.debugGradeCalcNoWeight,
          parameters: {'category': AnalyticsCategory.edgeCase.value},
        );
        Sentry.captureMessage(
          'Grade calculator reached impossible no-weight state for category: $targetCategoryTitle',
          level: SentryLevel.error,
        );
        return AppLocalizations.of(context).gradeCalculatorNoWeightMessage;
      case NeededGradeState.aboveTarget:
        return AppLocalizations.of(context).gradeCalculatorCategoryAboveTargetMessage(
          desiredGrade,
          GradeCalculatorMessages.zeroScore,
          targetCategoryTitle,
        );
      case NeededGradeState.unachievable:
        return AppLocalizations.of(
          context,
        ).gradeCalculatorCategoryUnachievableMessage(score, targetCategoryTitle, desiredGrade);
      case NeededGradeState.achievable:
        return AppLocalizations.of(
          context,
        ).gradeCalculatorCategoryAchievableMessage(score, targetCategoryTitle, desiredGrade);
      case NeededGradeState.gpaUnreachable:
      case NeededGradeState.unknown:
        throw StateError('A grade result reached state ${result.state}');
    }
  }

  String get _selectedCategoryTitle =>
      widget.categories.where((category) => category.id == _selectedTargetId).firstOrNull?.displayTitle ??
      AppLocalizations.of(context).gradeCalculatorThisCategoryFallback;

  Widget _buildTargetDropdown() {
    final targetItems = _buildTargetItems();
    return HeliumDropdown<int>(
      label: _hasExplicitWeights
          ? AppLocalizations.of(context).gradeCalculatorCategoryLabel
          : AppLocalizations.of(context).gradeCalculatorAssignmentLabel,
      initialValue: targetItems.firstWhereOrNull((item) => item.value == _selectedTargetId),
      items: targetItems,
      onChanged: (item) => _onTargetChanged(item?.value),
    );
  }

  List<DropdownItemModel<int>> _buildTargetItems() {
    if (!_hasExplicitWeights) {
      return _eligibleTargetAssignments.map((item) {
        return DropdownItemModel<int>(
          id: item.id,
          value: item.id,
          label: AppLocalizations.of(context).gradeCalculatorAssignmentOption(
            item.title,
            HeliumNumber.format(item.pointsPossible!, fractionDigits: 1, trimZeros: true),
          ),
          iconData: Icons.assignment_outlined,
          iconColor: widget.courseColor,
        );
      }).toList();
    }

    return _eligibleTargetCategories.map((category) {
      return DropdownItemModel<int>(
        id: category.id,
        value: category.id,
        label: '${category.displayTitle} (${HeliumNumber.formatPercent(category.weight, fractionDigits: 0)})',
        iconData: Icons.category_outlined,
        iconColor: category.color,
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<GradeBloc, GradeState>(listener: _onGradeState, child: _buildCalculator(context));
  }

  Widget _buildCalculator(BuildContext context) {
    if (_eligibleTargetIds.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EmptyCard(
            icon: Icons.hourglass_empty,
            title: AppLocalizations.of(context).gradeCalculatorComeBackLaterTitle,
            message: _hasExplicitWeights
                ? AppLocalizations.of(context).gradeCalculatorNeedsLastUngradedMessage
                : AppLocalizations.of(context).gradeCalculatorNeedsUngradedMessage,
          ),
          const SizedBox(height: AppConstants.itemGap),
          HeliumElevatedButton(
            buttonText: AppLocalizations.of(context).gradeCalculatorCalculateButton,
            onPressed: _calculate,
            enabled: false,
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTargetDropdown(),
                const SizedBox(height: AppConstants.itemGap),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SpinnerField(
                    key: ValueKey(widget.mode),
                    label: _isGpaMode
                        ? AppLocalizations.of(context).gradeCalculatorDesiredGpaLabel
                        : AppLocalizations.of(context).gradeCalculatorDesiredGradeLabel,
                    controller: _desiredGradeController,
                    minValue: _isGpaMode ? _minGpa : 0,
                    maxValue: _isGpaMode ? _maxGpa : 100,
                    step: _isGpaMode ? _gpaStep : 0.5,
                    allowDecimal: true,
                    maxSpinnerWidth: 120,
                    onChanged: _onDesiredChanged,
                  ),
                ),
                if (_validationErrorMessage != null) ...[
                  const SizedBox(height: AppConstants.itemGap),
                  RevealOnMount(
                    key: ValueKey(_validationErrorMessage),
                    child: ErrorContainer(text: _validationErrorMessage!, icon: Icons.warning_amber),
                  ),
                ] else if (_result != null) ...[
                  const SizedBox(height: AppConstants.itemGap),
                  RevealOnMount(key: ObjectKey(_result), child: _buildResultContainer(_result!)),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppConstants.itemGap),
        HeliumElevatedButton(
          buttonText: AppLocalizations.of(context).gradeCalculatorCalculateButton,
          onPressed: _calculate,
          isLoading: _isCalculating,
        ),
      ],
    );
  }

  Widget _buildResultContainer(NeededGradeModel result) {
    if (result.state == NeededGradeState.unknown) {
      return ErrorContainer(text: HeliumException.unexpectedErrorMessage, icon: Icons.warning_amber);
    }
    if (result.isAchievable) return SuccessContainer(text: _resultMessage(result));
    return result.state == NeededGradeState.unachievable || result.state == NeededGradeState.gpaUnreachable
        ? WarningContainer(text: _resultMessage(result))
        : ErrorContainer(text: _resultMessage(result), icon: Icons.warning_amber);
  }

  void _onTargetChanged(int? value) {
    setState(() {
      _selectedTargetId = value;
      _clearResult();
    });
  }

  void _onDesiredChanged(String _) {
    setState(_clearResult);
  }
}
