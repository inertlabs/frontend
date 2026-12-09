import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/ui/components/helium_text_form_field.dart';

class HeliumSearchField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;
  final TapRegionCallback? onTapOutside;

  /// Shown in place of the search icon, such as a loading indicator.
  final Widget? prefixIcon;

  /// Follows the clear button, once there is text to clear.
  final HeliumFieldAction? trailing;

  const HeliumSearchField({
    super.key,
    required this.controller,
    this.focusNode,
    required this.onChanged,
    this.onSubmitted,
    this.onTapOutside,
    this.prefixIcon,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _clearOnEscape,
      child: ValueListenableBuilder<TextEditingValue>(valueListenable: controller, builder: _buildField),
    );
  }

  Widget _buildField(BuildContext context, TextEditingValue value, Widget? _) {
    return HeliumTextFormField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      onTapOutside: onTapOutside,
      hintText: AppLocalizations.of(context).commonSearchHint,
      prefixIcon: Icons.search,
      prefix: prefixIcon,
      dense: true,
      suffixActions: [
        if (value.text.isNotEmpty)
          HeliumFieldAction(
            icon: Icons.close,
            tooltip: AppLocalizations.of(context).commonClearTooltip,
            onPressed: _clear,
          ),
        ?trailing,
      ],
    );
  }

  KeyEventResult _clearOnEscape(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.escape || controller.text.isEmpty) {
      return KeyEventResult.ignored;
    }
    _clear();
    return KeyEventResult.handled;
  }

  void _clear() {
    controller.clear();
    onChanged('');
  }
}
