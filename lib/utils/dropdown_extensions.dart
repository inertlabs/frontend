import 'package:heliumapp/data/models/dropdown_item_model.dart';

extension DropdownItemsExtension on Map<int, String> {
  List<DropdownItemModel<String>> toDropdownItems() {
    return entries.map((entry) => DropdownItemModel(id: entry.key, value: entry.value)).toList();
  }
}
