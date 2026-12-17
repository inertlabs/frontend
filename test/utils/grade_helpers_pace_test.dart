import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/utils/grade_helpers.dart';

void main() {
  group('GradeHelper', () {
    group('completionPercent', () {
      test('no homework is 0 percent', () {
        // GIVEN
        const numHomework = 0;

        // WHEN
        final percent = GradeHelper.completionPercent(numHomework, 0);

        // THEN
        expect(percent, 0);
      });

      test('one of three completed rounds down to 33', () {
        // GIVEN
        const numHomework = 3;

        // WHEN
        final percent = GradeHelper.completionPercent(numHomework, 1);

        // THEN
        expect(percent, 33);
      });

      test('two of three completed rounds up to 67', () {
        // GIVEN
        const numHomework = 3;

        // WHEN
        final percent = GradeHelper.completionPercent(numHomework, 2);

        // THEN
        expect(percent, 67);
      });

      test('all completed is 100 percent', () {
        // GIVEN
        const numHomework = 7;

        // WHEN
        final percent = GradeHelper.completionPercent(numHomework, 7);

        // THEN
        expect(percent, 100);
      });
    });

    group('paceStatus', () {
      test('no homework is warming up', () {
        // GIVEN
        const numHomework = 0;

        // WHEN
        final status = GradeHelper.paceStatus(
          numHomework: numHomework,
          numHomeworkCompleted: 0,
          timePercent: 50,
          onTrackTolerance: 5,
        );

        // THEN
        expect(status, PaceStatus.warmingUp);
      });

      test('term not started with nothing completed is warming up', () {
        // GIVEN
        const timePercent = 0;

        // WHEN
        final status = GradeHelper.paceStatus(
          numHomework: 10,
          numHomeworkCompleted: 0,
          timePercent: timePercent,
          onTrackTolerance: 5,
        );

        // THEN
        expect(status, PaceStatus.warmingUp);
      });

      test('term not started with work completed is ahead', () {
        // GIVEN
        const timePercent = 0;

        // WHEN
        final status = GradeHelper.paceStatus(
          numHomework: 10,
          numHomeworkCompleted: 1,
          timePercent: timePercent,
          onTrackTolerance: 5,
        );

        // THEN
        expect(status, PaceStatus.ahead);
      });

      test('every assignment completed is all done', () {
        // GIVEN
        const numHomework = 10;

        // WHEN
        final status = GradeHelper.paceStatus(
          numHomework: numHomework,
          numHomeworkCompleted: 10,
          timePercent: 50,
          onTrackTolerance: 5,
        );

        // THEN
        expect(status, PaceStatus.allDone);
      });

      test('every assignment completed before the term starts is all done', () {
        // GIVEN
        const timePercent = 0;

        // WHEN
        final status = GradeHelper.paceStatus(
          numHomework: 10,
          numHomeworkCompleted: 10,
          timePercent: timePercent,
          onTrackTolerance: 5,
        );

        // THEN
        expect(status, PaceStatus.allDone);
      });

      test('completion exactly tolerance ahead of time is on track', () {
        // GIVEN
        const timePercent = 45;

        // WHEN
        final status = GradeHelper.paceStatus(
          numHomework: 100,
          numHomeworkCompleted: 50,
          timePercent: timePercent,
          onTrackTolerance: 5,
        );

        // THEN
        expect(status, PaceStatus.onTrack);
      });

      test('completion one past tolerance ahead of time is ahead', () {
        // GIVEN
        const timePercent = 45;

        // WHEN
        final status = GradeHelper.paceStatus(
          numHomework: 100,
          numHomeworkCompleted: 51,
          timePercent: timePercent,
          onTrackTolerance: 5,
        );

        // THEN
        expect(status, PaceStatus.ahead);
      });

      test('completion matching time is on track', () {
        // GIVEN
        const timePercent = 45;

        // WHEN
        final status = GradeHelper.paceStatus(
          numHomework: 100,
          numHomeworkCompleted: 45,
          timePercent: timePercent,
          onTrackTolerance: 5,
        );

        // THEN
        expect(status, PaceStatus.onTrack);
      });

      test('completion exactly tolerance behind time is on track', () {
        // GIVEN
        const timePercent = 45;

        // WHEN
        final status = GradeHelper.paceStatus(
          numHomework: 100,
          numHomeworkCompleted: 40,
          timePercent: timePercent,
          onTrackTolerance: 5,
        );

        // THEN
        expect(status, PaceStatus.onTrack);
      });

      test('completion one past tolerance behind time is behind', () {
        // GIVEN
        const timePercent = 45;

        // WHEN
        final status = GradeHelper.paceStatus(
          numHomework: 100,
          numHomeworkCompleted: 39,
          timePercent: timePercent,
          onTrackTolerance: 5,
        );

        // THEN
        expect(status, PaceStatus.behind);
      });
    });

    group('gradeUrgency', () {
      test('grade at threshold plus tolerance is urgency 1', () {
        // GIVEN
        const grade = 75.0;

        // WHEN
        final urgency = GradeHelper.gradeUrgency(grade, 70, 5);

        // THEN
        expect(urgency, 1);
      });

      test('grade just below threshold plus tolerance is urgency 2', () {
        // GIVEN
        const grade = 74.9;

        // WHEN
        final urgency = GradeHelper.gradeUrgency(grade, 70, 5);

        // THEN
        expect(urgency, 2);
      });

      test('grade at the threshold is urgency 2', () {
        // GIVEN
        const grade = 70.0;

        // WHEN
        final urgency = GradeHelper.gradeUrgency(grade, 70, 5);

        // THEN
        expect(urgency, 2);
      });

      test('grade just below the threshold is urgency 3', () {
        // GIVEN
        const grade = 69.9;

        // WHEN
        final urgency = GradeHelper.gradeUrgency(grade, 70, 5);

        // THEN
        expect(urgency, 3);
      });
    });
  });
}
