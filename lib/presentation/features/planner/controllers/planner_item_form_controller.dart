import 'package:flutter/material.dart';
import 'package:heliumapp/presentation/features/shared/controllers/basic_form_controller.dart';
import 'package:heliumapp/presentation/features/shared/controllers/linked_note_form_fields.dart';
import 'package:heliumapp/utils/format_helpers.dart';
import 'package:heliumapp/utils/grade_helpers.dart';

class PlannerItemFormController extends BasicFormController with LinkedNoteFormFields {
  final TextEditingController titleController = TextEditingController();
  final TextEditingController gradeController = TextEditingController(text: '/100');
  final gradeFocusNode = FocusNode();
  double pointsPossible = 100;

  /// The grade before the current edit, or empty when the field held only the points.
  String settledGrade = '';

  int? selectedCourse;
  int? selectedCategory;
  List<int> selectedResources = [];
  bool isAllDay = false;
  bool isCompleted = false;
  bool showEndDateTime = false;
  DateTime startDate = DateTime.now();
  DateTime endDate = DateTime.now();
  TimeOfDay startTime = const TimeOfDay(hour: 12, minute: 0);
  TimeOfDay endTime = const TimeOfDay(hour: 12, minute: 50);

  /// Tracks whether the user has expressed a time preference for this item
  /// (either by manually picking a time, or by opening the dialog with a
  /// pre-set time from a timeline tap / existing item). When true, course
  /// changes will not overwrite [startTime] / [endTime] with the course
  /// schedule's class time. Parallels [isChanged] but scoped to time only.
  bool userChangedTime = false;
  double priorityValue = 50.0;
  bool userChangedPriority = false;

  void dispose() {
    titleController.dispose();
    gradeController.dispose();
    gradeFocusNode.dispose();
    disposeLinkedNote();
  }

  /// The grade as typed, or empty when only the points possible are entered (`/150`).
  String get enteredGrade => _hasOnlyPoints ? '' : _gradeText;

  /// Rewrites the grade as an explicit `x/y` fraction, where a bare number reads as points out of [pointsPossible].
  /// With no grade the points stay, as `/y`. Idempotent.
  void normalizeGrade() {
    final grade = GradeHelper.expandGrade(enteredGrade, pointsPossible: pointsPossible);
    if (_hasOnlyPoints) {
      pointsPossible = GradeHelper.pointsPossibleOf(_gradeText);
    } else if (GradeHelper.parseGrade(grade) != null) {
      pointsPossible = GradeHelper.pointsPossibleOf(grade);
    }
    settledGrade = grade;
    gradeController.text = grade.isEmpty ? _pointsText : HeliumNumber.localize(grade);
  }

  /// With only the points entered, selects them, or once complete, puts the cursor where the points earned go.
  void placeGradeCursor() {
    if (!_hasOnlyPoints) return;
    gradeController.selection = isCompleted
        ? const TextSelection.collapsed(offset: 0)
        : TextSelection(baseOffset: 1, extentOffset: gradeController.text.length);
  }

  bool get _hasOnlyPoints => _gradeText.startsWith('/');

  /// The entered text, where a grade typed with its own `/` or `%` beside the points replaces them: `45/60/100` and
  /// `/45/60` both read as `45/60`.
  String get _gradeText {
    final text = gradeController.text;
    if (settledGrade.isNotEmpty) return text;

    final typed = text.startsWith('/')
        ? text.substring(1)
        : text.endsWith(_pointsText)
        ? text.substring(0, text.length - _pointsText.length)
        : text;
    return typed.contains(RegExp('^[^/]+[/%]')) ? typed : text;
  }

  String get _pointsText => HeliumNumber.localize('/${HeliumNumber.canonical(pointsPossible)}');
}
