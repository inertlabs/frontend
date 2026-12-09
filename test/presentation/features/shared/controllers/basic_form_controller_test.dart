import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/data/models/dropdown_item_model.dart';
import 'package:heliumapp/presentation/features/shared/controllers/basic_form_controller.dart';

void main() {
  group('BasicFormController.validateRequiredSelection', () {
    test('accepts a selection', () {
      // WHEN/THEN
      expect(
        BasicFormController.validateRequiredSelection(DropdownItemModel(id: 1, value: 'Email', label: 'Email')),
        isNull,
      );
    });

    test('blocks saving with no selection', () {
      // WHEN/THEN
      expect(
        BasicFormController.validateRequiredSelection<String>(null),
        'This field is required',
        reason: 'a value this app version does not know shows no selection and is never saved over unseen',
      );
    });
  });
}
