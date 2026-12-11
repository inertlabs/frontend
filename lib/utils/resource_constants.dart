// AUTO-GENERATED — DO NOT EDIT.
// Written from platform/helium/common/enums.py by:
//   platform/bin/sync-shared-constants.py

import 'package:heliumapp/config/locale_notifier.dart';
import 'package:heliumapp/data/models/dropdown_item_model.dart';
import 'package:heliumapp/utils/dropdown_extensions.dart';

class ResourceConstants {
  static const int statusDigital = 7;

  static const int conditionDigital = 8;

  static Map<int, String> get statusLabels {
    final l10n = LocaleNotifier().localizations;
    return {
      0: l10n.resourceStatusOwned,
      1: l10n.resourceStatusRented,
      2: l10n.resourceStatusOrdered,
      4: l10n.resourceStatusNeeded,
      6: l10n.resourceStatusToSell,
      7: l10n.resourceStatusDigital,
    };
  }

  static List<DropdownItemModel<String>> get statusItems {
    final items = statusLabels.toDropdownItems();
    return [...items.where((item) => item.id == statusDigital), ...items.where((item) => item.id != statusDigital)];
  }

  static Map<int, String> get conditionLabels {
    final l10n = LocaleNotifier().localizations;
    return {
      0: l10n.resourceConditionBrandNew,
      1: l10n.resourceConditionRefurbished,
      2: l10n.resourceConditionUsedLikeNew,
      3: l10n.resourceConditionUsedVeryGood,
      4: l10n.resourceConditionUsedGood,
      5: l10n.resourceConditionUsedAcceptable,
      6: l10n.resourceConditionUsedPoor,
      7: l10n.resourceConditionBroken,
      8: l10n.resourceConditionDigital,
    };
  }

  static List<DropdownItemModel<String>> get conditionItems => conditionLabels.toDropdownItems();
}
