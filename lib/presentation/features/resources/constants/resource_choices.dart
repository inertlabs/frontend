import 'package:heliumapp/data/models/dropdown_item_model.dart';
import 'package:heliumapp/utils/resource_constants.dart';
import 'package:heliumapp/utils/unknown_enum_value.dart';

class ResourceChoices {
  /// The dropdown item for a resource status (backend enum value), or null for
  /// one this app version doesn't know.
  static DropdownItemModel<String>? itemForStatus(int status) =>
      UnknownEnumValue.find(ResourceConstants.statusItems, (item) => item.id == status, 'resource.status', status);

  /// The dropdown item for a resource condition (backend enum value), or null
  /// for one this app version doesn't know.
  static DropdownItemModel<String>? itemForCondition(int condition) => UnknownEnumValue.find(
    ResourceConstants.conditionItems,
    (item) => item.id == condition,
    'resource.condition',
    condition,
  );
}
