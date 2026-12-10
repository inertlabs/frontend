import 'package:flutter/material.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/ui/components/helium_text_form_field.dart';

class HeliumPasswordField extends StatefulWidget {
  final String? label;
  final String? hintText;
  final IconData prefixIcon;
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final void Function(String)? onFieldSubmitted;
  final void Function(String)? onChanged;
  final Iterable<String>? autofillHints;
  final bool autofocus;

  const HeliumPasswordField({
    super.key,
    this.label,
    this.hintText,
    this.prefixIcon = Icons.lock_outline,
    required this.controller,
    this.validator,
    this.onFieldSubmitted,
    this.onChanged,
    this.autofillHints,
    this.autofocus = false,
  });

  @override
  State<HeliumPasswordField> createState() => _HeliumPasswordFieldState();
}

class _HeliumPasswordFieldState extends State<HeliumPasswordField> {
  bool _isVisible = false;

  @override
  Widget build(BuildContext context) {
    return HeliumTextFormField(
      label: widget.label,
      hintText: widget.hintText ?? '',
      prefixIcon: widget.prefixIcon,
      controller: widget.controller,
      validator: widget.validator,
      onFieldSubmitted: widget.onFieldSubmitted,
      onChanged: widget.onChanged,
      obscureText: !_isVisible,
      autofocus: widget.autofocus,
      autofillHints: widget.autofillHints,
      suffixActions: [
        HeliumFieldAction(
          icon: _isVisible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          tooltip: _isVisible
              ? AppLocalizations.of(context).passwordHideLabel
              : AppLocalizations.of(context).passwordShowLabel,
          onPressed: _toggleVisibility,
          focusable: false,
        ),
      ],
    );
  }

  void _toggleVisibility() {
    setState(() {
      _isVisible = !_isVisible;
    });
  }
}
