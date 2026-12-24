import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/presentation/features/planner/controllers/planner_item_form_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PlannerItemFormController', () {
    late PlannerItemFormController controller;

    setUp(() => controller = PlannerItemFormController());

    tearDown(() => controller.dispose());

    test('starts ungraded, out of 100', () {
      expect(controller.gradeController.text, '/100');
      expect(controller.enteredGrade, '');
    });

    test('the grade reads against the points already set', () {
      for (final (entered, text, grade, points) in [
        ('25', '25/200', '25/200', 200.0),
        ('90%', '180/200', '180/200', 200.0),
        ('45/50', '45/50', '45/50', 50.0),
        ('/7,5', '/7.5', '', 7.5),
        ('', '/200', '', 200.0),
        ('5/0', '/200', '', 200.0),
        ('/', '/100', '', 100.0),
        ('135/', '135/', '135/', 200.0),
      ]) {
        // GIVEN
        controller.pointsPossible = 200;
        controller.gradeController.text = entered;

        // WHEN
        controller.normalizeGrade();
        controller.normalizeGrade();

        // THEN
        expect(controller.gradeController.text, text, reason: entered);
        expect(controller.enteredGrade, grade, reason: entered);
        expect(controller.pointsPossible, points, reason: entered);
      }
    });

    test('a grade typed with its own points or as a percentage replaces the points shown', () {
      for (final (shown, entered, text) in [
        ('/100', '45/60/100', '45/60'),
        ('/100', '/18/20', '18/20'),
        ('/150', '90%/150', '135/150'),
        ('/150', '/90%', '135/150'),
        ('/150', '135/150', '135/150'),
        ('/100', '45/60/70', '45/60/70'),
        ('45/60', '50/45/60', '50/45/60'),
      ]) {
        // GIVEN
        controller.gradeController.text = shown;
        controller.normalizeGrade();

        // WHEN
        controller.gradeController.text = entered;
        controller.normalizeGrade();

        // THEN
        expect(controller.gradeController.text, text, reason: '$entered over $shown');

        controller.gradeController.clear();
        controller.normalizeGrade();
      }
    });

    test('focusing a grade with only points selects them, or once complete, starts before them', () {
      for (final (isCompleted, start, end) in [(false, 1, 4), (true, 0, 0)]) {
        // GIVEN
        controller.gradeController.text = '/150';
        controller.isCompleted = isCompleted;

        // WHEN
        controller.placeGradeCursor();

        // THEN
        expect(controller.gradeController.selection.start, start);
        expect(controller.gradeController.selection.end, end);
      }
    });
  });
}
