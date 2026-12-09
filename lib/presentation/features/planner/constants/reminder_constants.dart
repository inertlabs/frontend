import 'package:flutter/material.dart';
import 'package:heliumapp/config/locale_notifier.dart';
import 'package:heliumapp/data/models/dropdown_item_model.dart';
import 'package:heliumapp/utils/unknown_enum_value.dart';

class ReminderConstants {
  static const List<String> offsetTypes = ['Minutes', 'Hours', 'Days', 'Weeks'];

  /// The dropdown item for a reminder type (backend enum value), or null for
  /// one this app version doesn't know.
  static DropdownItemModel<String>? itemForType(int type) =>
      UnknownEnumValue.find(typeItems, (t) => t.id == type, 'reminder.type', type);

  /// The dropdown item for a reminder offset type (backend enum value), or
  /// null for one this app version doesn't know.
  static DropdownItemModel<String>? itemForOffsetType(int offsetType) =>
      UnknownEnumValue.find(offsetTypeItems, (t) => t.id == offsetType, 'reminder.offset_type', offsetType);

  /// The reminder type (backend enum value) for its dropdown [value].
  static int typeForValue(String value) => typeItems.firstWhere((t) => t.value == value).id;

  /// The dropdown items for the reminder types the platform delivers, plus
  /// [current], the type a student already chose, so it reads as itself even
  /// while it isn't delivered.
  static List<DropdownItemModel<String>> typeItemsFor(List<int> available, {int? current}) =>
      typeItems.where((t) => available.contains(t.id) || t.id == current).toList();

  /// The type a new reminder starts on: the student's [defaultType], or the
  /// first delivered type while that one isn't delivered.
  static int newReminderType(int defaultType, List<int> available) =>
      available.contains(defaultType) ? defaultType : available.first;

  static List<DropdownItemModel<String>> get typeItems => [
    DropdownItemModel(
      id: 1,
      value: 'Email',
      label: LocaleNotifier().localizations.reminderTypeEmail,
      iconData: Icons.mail_outline,
    ),
    DropdownItemModel(
      id: 3,
      value: 'Push',
      label: LocaleNotifier().localizations.reminderTypePush,
      iconData: Icons.phone_android_outlined,
    ),
  ];

  static List<DropdownItemModel<String>> get offsetTypeItems {
    final l10n = LocaleNotifier().localizations;
    final labels = [
      l10n.reminderOffsetUnitMinutes,
      l10n.reminderOffsetUnitHours,
      l10n.reminderOffsetUnitDays,
      l10n.reminderOffsetUnitWeeks,
    ];
    return [
      for (final (index, offsetType) in offsetTypes.indexed)
        DropdownItemModel(id: index, value: offsetType, label: labels[index]),
    ];
  }
}
