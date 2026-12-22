import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/platform_behavior.dart';
import 'package:heliumapp/utils/spell_check_helpers.dart';
import 'package:heliumapp/utils/tab_moves_focus_formatter.dart';

/// A button inside a field's outline, after its text.
class HeliumFieldAction {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool? isSelected;

  /// The icon's color; muted when omitted.
  final Color? color;

  /// Whether Tab stops on it; off where Tab should go from the text straight to the form's next field or button.
  final bool focusable;

  final bool enabled;

  const HeliumFieldAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.isSelected,
    this.color,
    this.focusable = true,
    this.enabled = true,
  });
}

class HeliumTextFormField extends StatefulWidget {
  final String? label;
  final String hintText;
  final IconData? prefixIcon;

  /// Shown in place of [prefixIcon], such as a loading indicator.
  final Widget? prefix;

  final String? initialValue;
  final bool autofocus;
  final TextEditingController? controller;
  final String? Function(String?)? validator;
  final List<HeliumFieldAction> suffixActions;
  final bool obscureText;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;
  final bool readOnly;
  final int maxLines;
  final ValueChanged<String>? onFieldSubmitted;
  final TapRegionCallback? onTapOutside;
  final GlobalKey<FormFieldState<String>>? fieldKey;
  final Iterable<String>? autofillHints;

  final bool? spellCheck;

  /// [AppStyles.denseFormFieldHeight] tall rather than [AppStyles.formFieldHeight], for a single line with no label
  /// or error text, such as search.
  final bool dense;

  const HeliumTextFormField({
    super.key,
    this.label,
    this.prefixIcon,
    this.prefix,
    this.initialValue,
    this.autofocus = false,
    this.controller,
    this.validator,
    this.hintText = '',
    this.suffixActions = const [],
    this.obscureText = false,
    this.keyboardType,
    this.inputFormatters,
    this.errorText,
    this.onChanged,
    this.focusNode,
    this.readOnly = false,
    this.maxLines = 1,
    this.spellCheck,
    this.onFieldSubmitted,
    this.onTapOutside,
    this.fieldKey,
    this.autofillHints,
    this.dense = false,
  });

  @override
  State<HeliumTextFormField> createState() => _HeliumTextFormFieldState();
}

class _HeliumTextFormFieldState extends State<HeliumTextFormField> {
  static const _verticalContentPaddingWithAffordance = 15.0;
  static const _iconConstraints = BoxConstraints(
    minWidth: kMinInteractiveDimension,
    minHeight: AppStyles.formFieldInnerHeight,
    maxHeight: AppStyles.formFieldInnerHeight,
  );
  static const _denseSuffixConstraints = BoxConstraints(
    minWidth: AppStyles.denseFormFieldHeight,
    minHeight: _denseInnerHeight,
    maxHeight: _denseInnerHeight,
  );
  static const _denseInnerHeight = AppStyles.denseFormFieldHeight - 2 * AppStyles.formFieldBorderWidth;

  Widget _buildTextFormField(BuildContext context) {
    final field = TextFormField(
      key: widget.fieldKey,
      initialValue: widget.initialValue,
      autofocus: widget.autofocus,
      controller: widget.controller,
      validator: widget.validator,
      focusNode: widget.focusNode,
      readOnly: widget.readOnly,
      maxLines: widget.maxLines,
      obscureText: widget.obscureText,
      spellCheckConfiguration: _spellCheckConfiguration,
      contextMenuBuilder: proseContextMenuBuilder,
      onChanged: widget.onChanged,
      keyboardType: widget.keyboardType,
      inputFormatters: [
        if (PlatformBehavior.typesTabAsText) const TabMovesFocusFormatter(),
        ...?widget.inputFormatters,
      ],
      autofillHints: widget.autofillHints,
      style: AppStyles.formText(context),
      textAlignVertical: TextAlignVertical.center,
      onFieldSubmitted: widget.onFieldSubmitted,
      onTapOutside: widget.onTapOutside,
      scrollPadding: const EdgeInsets.all(20).copyWith(bottom: 20 + MediaQuery.viewInsetsOf(context).bottom),
      decoration: AppStyles.formFieldDecoration(context, readOnly: widget.readOnly).copyWith(
        isDense: widget.dense,
        prefixIcon:
            widget.prefix ??
            (widget.prefixIcon != null
                ? Icon(
                    widget.prefixIcon,
                    color: context.colorScheme.onSurface.withValues(alpha: AppStyles.mutedIconAlpha),
                  )
                : null),
        prefixIconConstraints: widget.dense ? null : _iconConstraints,
        suffixIconConstraints: widget.dense ? _denseSuffixConstraints : _iconConstraints,
        contentPadding: EdgeInsets.symmetric(
          horizontal: AppStyles.formFieldContentPadding,
          vertical: widget.maxLines > 1 ? _verticalContentPaddingWithAffordance : 0,
        ),
        hintText: widget.hintText,
        hintStyle: AppStyles.formHint(context),
        suffixIcon: _buildSuffixActions(),
        errorText: widget.errorText,
      ),
    );
    final checkedField = _spellCheckConfiguration == null ? field : checkSpellingOnFocus(field);
    return widget.label == null ? checkedField : Semantics(label: widget.label, child: checkedField);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.dense) {
      return SizedBox(height: AppStyles.denseFormFieldHeight, child: _buildTextFormField(context));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ExcludeSemantics(child: Text(widget.label!, style: AppStyles.formLabel(context))),
        if (widget.label != null) const SizedBox(height: AppConstants.labelGap),
        _buildTextFormField(context),
      ],
    );
  }

  Widget? _buildSuffixActions() {
    if (widget.suffixActions.isEmpty) {
      return null;
    }
    return HeliumFieldActions(actions: widget.suffixActions, dense: widget.dense);
  }

  SpellCheckConfiguration? get _spellCheckConfiguration {
    final enabled = widget.spellCheck ?? (widget.maxLines > 1 && !widget.obscureText);
    return enabled ? proseSpellCheck : null;
  }
}

/// The [HeliumFieldAction]s at the end of a field's outline.
class HeliumFieldActions extends StatelessWidget {
  final List<HeliumFieldAction> actions;
  final bool dense;

  const HeliumFieldActions({super.key, required this.actions, this.dense = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppStyles.formFieldBorderWidth),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, action) in actions.indexed)
            _FieldActionButton(
              // Keyed from the end, so an action appearing before the others never takes over their buttons.
              key: ValueKey(actions.length - index),
              action: action,
              isLast: index == actions.length - 1,
              dense: dense,
            ),
        ],
      ),
    );
  }
}

class _FieldActionButton extends StatelessWidget {
  static const _cornerRadius = Radius.circular(AppStyles.formFieldBorderRadius);

  final HeliumFieldAction action;
  final bool isLast;
  final bool dense;

  const _FieldActionButton({super.key, required this.action, required this.isLast, required this.dense});

  @override
  Widget build(BuildContext context) {
    final isActive = action.isSelected ?? false;
    final fieldHeight = dense ? AppStyles.denseFormFieldHeight : AppStyles.formFieldHeight;
    return ExcludeFocus(excluding: !action.focusable, child: _buildButton(context, isActive, fieldHeight));
  }

  Widget _buildButton(BuildContext context, bool isActive, double fieldHeight) {
    return IconButton(
      onPressed: action.enabled ? action.onPressed : null,
      isSelected: action.isSelected,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.standard,
      constraints: BoxConstraints.tightFor(
        width: fieldHeight,
        height: fieldHeight - 2 * AppStyles.formFieldBorderWidth,
      ),
      style: IconButton.styleFrom(
        backgroundColor: isActive ? context.colorScheme.primary : null,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadiusDirectional.horizontal(end: isLast ? _cornerRadius : Radius.zero),
        ),
      ),
      icon: Icon(
        action.icon,
        size: dense ? 20 : null,
        color: isActive ? context.colorScheme.onPrimary : _iconColor(context),
      ),
      tooltip: action.tooltip,
    );
  }

  Color _iconColor(BuildContext context) {
    final color =
        action.color ??
        context.colorScheme.onSurface.withValues(alpha: AppStyles.increasedContrastAlpha(AppStyles.mutedIconAlpha));
    return action.enabled ? color : color.withValues(alpha: color.a * 0.4);
  }
}
