import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/config/locale_notifier.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/grade_helpers.dart';
import 'package:heliumapp/utils/grade_scale_constants.dart';

void main() {
  group('GradeHelper', () {
    group('regional number format', () {
      tearDown(
        () => LocaleNotifier().update(
          weekStartsOn: 0,
          dateFormat: 0,
          timeFormat: 0,
          numberFormat: 0,
          language: 'en',
          timeZone: 'UTC',
        ),
      );

      test('grades and weights display with a comma separator', () async {
        await LocaleNotifier().update(
          weekStartsOn: 0,
          dateFormat: 0,
          timeFormat: 0,
          numberFormat: RegionalFormatConstants.numberFormatComma,
          language: 'en',
          timeZone: 'UTC',
        );
        expect(GradeHelper.gradeForDisplay('85.5/100'), '85,50%');
        expect(GradeHelper.percentForDisplay('12.5', false), '12,5%');
        expect(GradeHelper.percentForDisplay('20', false), '20%');
      });
    });

    group('isUngraded', () {
      test('a numerator of -1 over points possible above 0 is ungraded', () {
        // WHEN
        final results = ['-1/100', '-1/150', '-1.0/100', '-1/7.5'].map(GradeHelper.isUngraded);

        // THEN
        expect(results, everyElement(isTrue));
      });

      test('a grade, a malformed value or no value is not ungraded', () {
        // WHEN
        final results = ['45/50', '0/100', '-2/100', '-1/0', '-1/-100', '-1', '', null].map(GradeHelper.isUngraded);

        // THEN
        expect(results, everyElement(isFalse));
      });
    });

    group('gradeToSave', () {
      test('an entered grade is saved as entered, normalized', () {
        // WHEN
        final grade = GradeHelper.gradeToSave(' 45/50 ', existingGrade: '-1/150');

        // THEN
        expect(grade, '45/50');
      });

      test('with no grade entered, an existing ungraded marker keeps its points', () {
        // WHEN
        final grade = GradeHelper.gradeToSave('', existingGrade: '-1/150');

        // THEN
        expect(grade, '-1/150');
      });

      test('with no grade entered, a new assignment is saved ungraded out of 100', () {
        // WHEN
        final grade = GradeHelper.gradeToSave('');

        // THEN
        expect(grade, '-1/100');
      });

      test('clearing a grade saves the assignment ungraded out of 100', () {
        // WHEN
        final grade = GradeHelper.gradeToSave('', existingGrade: '45/50');

        // THEN
        expect(grade, '-1/100');
      });
    });

    group('pointsPossibleOf', () {
      test('reads the points of graded and ungraded work, and 100 when there are none', () {
        // WHEN
        final points = ['135/150', '-1/7.5', '-1/0', '', null].map(GradeHelper.pointsPossibleOf);

        // THEN
        expect(points, [150, 7.5, 100, 100, 100]);
      });
    });

    group('expandGrade', () {
      test('out of 100, a bare number and a percentage are the same', () {
        // WHEN
        final grades = [
          '85',
          '85%',
          '17/20',
          '17/20%',
          '',
        ].map((text) => GradeHelper.expandGrade(text, pointsPossible: 100));

        // THEN
        expect(grades, ['85/100', '85/100', '17/20', '17/20', '']);
      });

      test('out of other points, a bare number is points earned and a percentage is a share of them', () {
        // WHEN
        final grades = [
          '135',
          '90%',
          '87,5%',
          '45/50',
          '135/150',
        ].map((text) => GradeHelper.expandGrade(text, pointsPossible: 150));

        // THEN
        expect(grades, ['135/150', '135/150', '131.25/150', '45/50', '135/150']);
      });

      test('never divides by zero', () {
        // WHEN
        final grades = ['0/0', '5/0'].map((text) => GradeHelper.expandGrade(text, pointsPossible: 150));

        // THEN
        expect(grades, ['0/150', '']);
      });
    });

    group('parseGrade', () {
      test('parses numeric grades', () {
        expect(GradeHelper.parseGrade(85.5), 85.5);
        expect(GradeHelper.parseGrade(90), 90.0);
        expect(GradeHelper.parseGrade(0), 0.0);
      });

      test('an ungraded marker worth any points is not a grade', () {
        // WHEN
        final results = ['-1/100', '-1/150', '-1.0/100', '-1/7.5'].map(GradeHelper.parseGrade);

        // THEN
        expect(results, everyElement(isNull));
      });

      test('a fraction with no points possible is not a grade', () {
        expect(GradeHelper.parseGrade('5/0'), isNull);
        expect(GradeHelper.parseGrade('0/0'), isNull);
        expect(GradeHelper.parseGrade('5/-10'), isNull);
      });

      test('parses fraction strings typed with a comma decimal separator', () {
        expect(GradeHelper.parseGrade('85,5/100'), 85.5);
        expect(GradeHelper.parseGrade('17/20,5'), closeTo(82.93, 0.01));
      });

      test('parses fraction strings to percentage', () {
        expect(GradeHelper.parseGrade('85/100'), 85.0);
        expect(GradeHelper.parseGrade('17/20'), 85.0);
        expect(GradeHelper.parseGrade('8.5/10'), 85.0);
      });

      test('returns null for ungraded markers', () {
        expect(GradeHelper.parseGrade(null), null);
        expect(GradeHelper.parseGrade(''), null);
        expect(GradeHelper.parseGrade('-1/100'), null);
        expect(GradeHelper.parseGrade(-1.0), null);
      });

      test('returns null for invalid input', () {
        expect(GradeHelper.parseGrade('invalid'), null);
        expect(GradeHelper.parseGrade('85/'), null);
      });
    });

    group('normalizeFraction', () {
      test('keeps the decimal point on both sides of a fraction', () {
        // GIVEN
        const typed = '8.5/10.25';

        // WHEN
        final normalized = GradeHelper.normalizeFraction(typed);

        // THEN
        expect(normalized, '8.5/10.25');
      });

      test('converts a comma decimal on both sides of a fraction to a point', () {
        // GIVEN
        const typed = '8,5/10,25';

        // WHEN
        final normalized = GradeHelper.normalizeFraction(typed);

        // THEN
        expect(normalized, '8.5/10.25');
      });
    });

    group('gradeForDisplay', () {
      test('formats grades as percentage with 2 decimals', () {
        expect(GradeHelper.gradeForDisplay(85.5), '85.50%');
        expect(GradeHelper.gradeForDisplay(90), '90.00%');
        expect(GradeHelper.gradeForDisplay('17/20'), '85.00%');
        expect(GradeHelper.gradeForDisplay(100.0), '100.00%');
        expect(GradeHelper.gradeForDisplay(0), '0.00%');
      });

      test('returns N/A for invalid/ungraded values', () {
        expect(GradeHelper.gradeForDisplay(null), 'N/A');
        expect(GradeHelper.gradeForDisplay(-1.0), 'N/A');
      });

      test('returns blank when showNaAsBlank is true', () {
        expect(GradeHelper.gradeForDisplay(null, true), '');
        expect(GradeHelper.gradeForDisplay('-1/100', true), '');
      });
    });

    group('percentForDisplay', () {
      test('formats percentages removing trailing zeros', () {
        expect(GradeHelper.percentForDisplay('85', null), '85%');
        expect(GradeHelper.percentForDisplay('85.5', null), '85.5%');
        expect(GradeHelper.percentForDisplay('85.50', null), '85.5%');
        expect(GradeHelper.percentForDisplay('85.00', null), '85%');
        expect(GradeHelper.percentForDisplay('0.01', null), '0.01%');
      });

      test('handles zero with zeroAsNa flag', () {
        expect(GradeHelper.percentForDisplay('0', true), 'N/A');
        expect(GradeHelper.percentForDisplay('0', false), '0%');
      });

      test('returns N/A for invalid input', () {
        expect(GradeHelper.percentForDisplay('invalid', null), 'N/A');
        expect(GradeHelper.percentForDisplay('', null), 'N/A');
      });
    });

    group('isCompatibleGradeScale', () {
      test('fits when the group awards every grade the class does', () {
        // WHEN
        final wholeOnPlusMinus = GradeHelper.isCompatibleGradeScale(
          GradeScaleTemplate.scales[1]!,
          GradeScaleTemplate.scales[2]!,
        );
        final plusMinusOnWhole = GradeHelper.isCompatibleGradeScale(
          GradeScaleTemplate.scales[2]!,
          GradeScaleTemplate.scales[1]!,
        );

        // THEN
        expect(wholeOnPlusMinus, isTrue);
        expect(plusMinusOnWhole, isFalse);
      });

      test('does not fit when either has no scale', () {
        // WHEN
        final noGroupScale = GradeHelper.isCompatibleGradeScale(GradeScaleTemplate.scales[1]!, const []);
        final noClassScale = GradeHelper.isCompatibleGradeScale(const [], GradeScaleTemplate.scales[1]!);

        // THEN
        expect(noGroupScale, isFalse);
        expect(noClassScale, isFalse);
      });
    });

    group('compatiblePresets', () {
      test('offers whole letters in a term graded with +/-', () {
        // WHEN
        final onPlusMinus = GradeHelper.compatiblePresets(GradeScaleTemplate.scales[2]!);
        final on433 = GradeHelper.compatiblePresets(GradeScaleTemplate.scales[3]!);

        // THEN
        expect(onPlusMinus, [1, 2]);
        expect(on433, [1, 3]);
      });

      test('offers no +/- in a term graded with whole letters', () {
        // WHEN
        final presets = GradeHelper.compatiblePresets(GradeScaleTemplate.scales[1]!);

        // THEN
        expect(presets, [1]);
      });

      test('matches grades by label as well as grade point', () {
        // WHEN
        final presets = GradeHelper.compatiblePresets(GradeScaleTemplate.scales[6]!);

        // THEN
        expect(presets, [6], reason: 'a 4 is an A on 4.0 but a B- on 9.0');
      });

      test('offers nothing when the group has no scale', () {
        // WHEN
        final presets = GradeHelper.compatiblePresets(const []);

        // THEN
        expect(presets, isEmpty);
      });
    });

    group('scoreDivisions', () {
      test('steps by whole points, or by a fraction of one that lands on full marks', () {
        // WHEN
        final divisions = [
          GradeHelper.scoreDivisions(20, 20),
          GradeHelper.scoreDivisions(20, 22),
          GradeHelper.scoreDivisions(7.5, 7.5),
          GradeHelper.scoreDivisions(7.5, 9),
          GradeHelper.scoreDivisions(12.25, 12.25),
          GradeHelper.scoreDivisions(0.5, 0.5),
          GradeHelper.scoreDivisions(1500, 1500),
        ];

        // THEN
        expect(divisions, [20, 22, 15, 18, 49, 1, 1000]);
      });
    });

    group('extraCreditCeiling', () {
      test('without extra credit the top is full marks', () {
        // WHEN
        final whole = GradeHelper.extraCreditCeiling(10, 9.5);
        final fractional = GradeHelper.extraCreditCeiling(7.5, 7.5);

        // THEN
        expect(whole, 10);
        expect(fractional, 7.5, reason: 'full marks is never rounded up into extra credit');
      });

      test('extra credit rounds the top up to a whole number', () {
        // WHEN
        final points = GradeHelper.extraCreditCeiling(10, 10.4);
        final percent = GradeHelper.extraCreditCeiling(100, 110);

        // THEN
        expect(points, 11);
        expect(percent, 110);
      });

      test('nothing possible keeps the top at zero', () {
        // WHEN
        final top = GradeHelper.extraCreditCeiling(0, 0);

        // THEN
        expect(top, 0);
      });
    });
  });
}
