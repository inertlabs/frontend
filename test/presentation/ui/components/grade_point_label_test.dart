import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/ui/components/grade_point_label.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  group('GradePointLabel.contentOf', () {
    test('shows the letter grade beside the grade point', () {
      // WHEN
      final content = GradePointLabel.contentOf(l10n, gradePoint: 3.3, credits: 3, letterGrade: 'B+');

      // THEN
      expect(content?.text, 'B+ • 3.30 GP', reason: 'the label never drops the grade point for width; its row decides');
      expect(content?.tooltip, 'Letter grade and grade point');
    });

    test('shows only the letter grade for a class without credits', () {
      // WHEN
      final content = GradePointLabel.contentOf(l10n, gradePoint: 3.3, credits: 0, letterGrade: 'B+');

      // THEN
      expect(content?.text, 'B+');
      expect(content?.tooltip, 'Letter grade');
    });

    test('shows only the grade point when the scale has no letters', () {
      // WHEN
      final content = GradePointLabel.contentOf(l10n, gradePoint: 2.5, credits: 3, letterGrade: '');

      // THEN
      expect(content?.text, '2.50 GP');
      expect(content?.tooltip, 'Grade point');
    });

    test('shows nothing without a letter grade or a grade point that counts', () {
      // WHEN
      final content = GradePointLabel.contentOf(l10n, gradePoint: 3.3, credits: 0);

      // THEN
      expect(content, isNull);
    });
  });
}
