import 'package:flutter/material.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/data/models/dropdown_item_model.dart';
import 'package:heliumapp/presentation/ui/components/helium_text_form_field.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';

class HeliumDropdown<T> extends StatelessWidget {
  static const _iconTextSpacing = 12.0;
  static const _indentWidth = 12.0;

  final String? label;
  final IconData? prefixIcon;
  final DropdownItemModel<T>? initialValue;
  final List<DropdownItemModel<T>> items;
  final void Function(DropdownItemModel<T>?)? onChanged;
  final String? Function(DropdownItemModel<T>?)? validator;
  final List<HeliumFieldAction> suffixActions;
  final String? helperText;
  final String? hint;
  final bool isLoading;

  const HeliumDropdown({
    super.key,
    this.label,
    this.prefixIcon,
    this.initialValue,
    required this.items,
    required this.onChanged,
    this.validator,
    this.suffixActions = const [],
    this.helperText,
    this.hint,
    this.isLoading = false,
  });

  Widget _buildItemRow(BuildContext context, DropdownItemModel<T> item, Color iconColor) {
    final isDisabled = onChanged == null;
    final ownIconColor = item.iconColor;
    final itemIconColor = ownIconColor == null
        ? iconColor
        : isDisabled
        ? ownIconColor.withValues(alpha: ownIconColor.a * 0.4)
        : ownIconColor;
    return Row(
      children: [
        if (item.iconData != null) ...[
          Icon(item.iconData, color: itemIconColor),
          const SizedBox(width: _iconTextSpacing),
        ],
        Flexible(
          child: Text(
            item.label,
            style: isDisabled
                ? AppStyles.formText(context).copyWith(color: context.colorScheme.onSurface.withValues(alpha: 0.38))
                : AppStyles.formText(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDisabled = onChanged == null;
    final iconColor = isDisabled ? context.colorScheme.primary.withValues(alpha: 0.4) : context.colorScheme.primary;
    // Flutter gives a field's icon slots a basic cursor, though here they open the menu like the rest of the field.
    final iconCursor = isDisabled ? MouseCursor.defer : SystemMouseCursors.click;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) Text(label!, style: AppStyles.formLabel(context)),
        if (label != null) const SizedBox(height: AppConstants.labelGap),
        Stack(
          children: [
            Semantics(
              label: label,
              button: true,
              child: Container(
                decoration: BoxDecoration(
                  color: isDisabled ? context.theme.scaffoldBackgroundColor : context.colorScheme.surface,
                  borderRadius: BorderRadius.circular(AppStyles.formFieldBorderRadius),
                ),
                child: DropdownButtonFormField<DropdownItemModel<T>>(
                  initialValue: initialValue,
                  decoration: AppStyles.formFieldDecoration(context).copyWith(
                    enabled: !isDisabled,
                    prefixIcon: prefixIcon != null
                        ? MouseRegion(
                            cursor: iconCursor,
                            child: Icon(prefixIcon, color: iconColor),
                          )
                        : null,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: AppStyles.formFieldContentPadding,
                      vertical: prefixIcon != null ? AppStyles.formFieldContentPadding : 0,
                    ),
                  ),
                  style: AppStyles.formText(context),
                  dropdownColor: context.colorScheme.surfaceContainer,
                  icon: MouseRegion(
                    cursor: iconCursor,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isLoading)
                          const SizedBox.square(
                            dimension: 24,
                            child: Padding(
                              padding: EdgeInsets.all(4),
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        else
                          Icon(Icons.keyboard_arrow_down, color: iconColor),
                        SizedBox(width: suffixActions.length * AppStyles.formFieldHeight),
                      ],
                    ),
                  ),
                  hint: hint == null ? null : Text(hint!, style: AppStyles.formText(context)),
                  isExpanded: true,
                  validator: validator,
                  items: items.map((item) {
                    if (item.isDivider) {
                      return DropdownMenuItem<DropdownItemModel<T>>(
                        enabled: false,
                        value: item,
                        child: const Divider(),
                      );
                    }
                    if (item.isHeader) {
                      return DropdownMenuItem<DropdownItemModel<T>>(
                        enabled: false,
                        value: item,
                        child: Text(
                          item.label,
                          style: AppStyles.formLabel(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }
                    final suffix = item.suffix;
                    return DropdownMenuItem<DropdownItemModel<T>>(
                      value: item,
                      child: Padding(
                        padding: EdgeInsetsDirectional.only(start: item.isIndented ? _indentWidth : 0),
                        child: suffix == null
                            ? _buildItemRow(context, item, iconColor)
                            : Row(
                                children: [
                                  Expanded(child: _buildItemRow(context, item, iconColor)),
                                  const SizedBox(width: _iconTextSpacing),
                                  Text(
                                    suffix,
                                    style: AppStyles.formText(context).copyWith(
                                      color: context.colorScheme.onSurface.withValues(
                                        alpha: isDisabled
                                            ? 0.38
                                            : AppStyles.increasedContrastAlpha(AppStyles.mutedTextAlpha),
                                      ),
                                    ),
                                    maxLines: 1,
                                  ),
                                ],
                              ),
                      ),
                    );
                  }).toList(),
                  onChanged: onChanged,
                ),
              ),
            ),
            if (suffixActions.isNotEmpty)
              PositionedDirectional(
                top: AppStyles.formFieldBorderWidth,
                end: 0,
                child: HeliumFieldActions(actions: suffixActions),
              ),
          ],
        ),
        if (helperText != null) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: AppStyles.formFieldContentPadding),
            child: Text(
              helperText!,
              style: AppStyles.smallSecondaryText(
                context,
              ).copyWith(color: context.colorScheme.onSurface.withValues(alpha: AppStyles.mutedTextAlpha)),
            ),
          ),
        ],
      ],
    );
  }
}
