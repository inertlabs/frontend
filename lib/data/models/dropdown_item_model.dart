import 'package:flutter/material.dart';
import 'package:heliumapp/data/models/base_model.dart';

class DropdownItemModel<T> extends BaseModel {
  final T? value;
  final String? _label;
  final String? suffix;
  final String? searchText;
  final IconData? iconData;
  final Color? iconColor;
  final bool isDivider;
  final bool isHeader;
  final bool isIndented;

  DropdownItemModel({
    required super.id,
    this.value,
    String? label,
    this.suffix,
    this.searchText,
    this.iconData,
    this.iconColor,
    this.isDivider = false,
    this.isHeader = false,
    this.isIndented = false,
  }) : _label = label;

  String get label => _label ?? value.toString();
}
