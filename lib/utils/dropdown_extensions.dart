import 'package:heliumapp/data/models/dropdown_item_model.dart';

extension DropdownItemsExtension on List<String> {
  List<DropdownItemModel<String>> toDropdownItems() {
    return indexed.map((item) => DropdownItemModel(id: item.$1, value: item.$2)).toList();
  }
}
