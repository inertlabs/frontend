import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/platform_behavior.dart';
import 'package:heliumapp/utils/spell_check_helpers.dart';
import 'package:heliumapp/utils/tab_moves_focus_formatter.dart';

/// A button inside a [HeliumTextFormField]'s outline, after its text.
class HeliumFieldAction {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool? isSelected;

  /// Whether Tab stops on it; off where Tab should go from the text straight to the form's next field or button.
  final bool focusable;

  const HeliumFieldAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.isSelected,
    this.focusable = true,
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
  final Widget? trailingIconButton;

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
    this.trailingIconButton,
    this.dense = false,
  });

  @override
  State<HeliumTextFormField> createState() => _HeliumTextFormFieldState();
}

class _HeliumTextFormFieldState extends State<HeliumTextFormField> {
  static const _trailingButtonSize = 48.0;
  static const _trailingButtonLabelOffset = 30.0;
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
  bool _isTrailingButtonEnabled = false;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null && widget.trailingIconButton != null) {
      widget.controller!.addListener(_onTextChanged);
      _onTextChanged();
    }
  }

  @override
  void dispose() {
    if (widget.controller != null && widget.trailingIconButton != null) {
      widget.controller!.removeListener(_onTextChanged);
    }
    super.dispose();
  }

  void _onTextChanged() {
    final text = widget.controller!.text;
    final validationResult = widget.validator?.call(text);

    setState(() {
      _isTrailingButtonEnabled = text.isNotEmpty && validationResult == null;
    });
  }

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
    return widget.label == null ? field : Semantics(label: widget.label, child: field);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.dense) {
      return SizedBox(height: AppStyles.denseFormFieldHeight, child: _buildTextFormField(context));
    }

    final formField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ExcludeSemantics(child: Text(widget.label!, style: AppStyles.formLabel(context))),
        if (widget.label != null) const SizedBox(height: AppConstants.labelGap),
        _buildTextFormField(context),
      ],
    );

    if (widget.trailingIconButton != null) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: formField),
          const SizedBox(width: 8),
          Padding(
            padding: EdgeInsets.only(top: widget.label != null ? _trailingButtonLabelOffset : 0),
            child: SizedBox(
              width: _trailingButtonSize,
              height: _trailingButtonSize,
              child: IgnorePointer(
                ignoring: !_isTrailingButtonEnabled,
                child: Opacity(opacity: _isTrailingButtonEnabled ? 1.0 : 0.4, child: widget.trailingIconButton),
              ),
            ),
          ),
        ],
      );
    }

    return formField;
  }

  Widget? _buildSuffixActions() {
    final actions = widget.suffixActions;
    if (actions.isEmpty) {
      return null;
    }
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
              dense: widget.dense,
            ),
        ],
      ),
    );
  }

  SpellCheckConfiguration? get _spellCheckConfiguration {
    final enabled = widget.spellCheck ?? (widget.maxLines > 1 && !widget.obscureText);
    return enabled ? proseSpellCheck : null;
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
      onPressed: action.onPressed,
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
        color: isActive
            ? context.colorScheme.onPrimary
            : context.colorScheme.onSurface.withValues(
                alpha: AppStyles.increasedContrastAlpha(AppStyles.mutedIconAlpha),
              ),
      ),
      tooltip: action.tooltip,
    );
  }
}
