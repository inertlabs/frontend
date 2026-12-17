import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/presentation/features/grades/dialogs/grade_calculator_dialog.dart';
import 'package:heliumapp/presentation/ui/components/spinner_field.dart';
import 'package:heliumapp/utils/format_helpers.dart';
import 'package:heliumapp/utils/grade_helpers.dart';
import 'package:heliumapp/utils/grade_scale_constants.dart';

void main() {
  group('GradeCalculatorDialog', () {
    test('in GPA mode, caps the GPA at the top of the class scale', () {
      // GIVEN
      final scale = GradeScaleTemplate.scales[2]!;

      // WHEN
      final capped = SpinnerField.cappedText(
        '4.5',
        minValue: GradeHelper.minGradePoint(scale),
        maxValue: GradeHelper.maxGradePoint(scale),
        allowDecimal: true,
      );

      // THEN
      expect(HeliumNumber.parse(capped!), 4.0);
    });

    test('takes a result for the grade it was asked for', () {
      // WHEN
      final answers = GradeCalculatorDialog.answersEntered(
        (courseId: 1, targetId: 2, desiredGrade: 85, desiredGpa: null),
        courseId: 1,
        targetId: 2,
        isGpaMode: false,
        desiredText: '85',
      );

      // THEN
      expect(answers, isTrue);
    });

    test('ignores a result for a grade changed while it was calculating', () {
      // WHEN
      final answers = GradeCalculatorDialog.answersEntered(
        (courseId: 1, targetId: 2, desiredGrade: 85, desiredGpa: null),
        courseId: 1,
        targetId: 2,
        isGpaMode: false,
        desiredText: '90',
      );

      // THEN
      expect(answers, isFalse, reason: 'the result answers 85%, not the 90% now entered');
    });
  });
}
