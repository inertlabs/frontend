import 'package:flutter/material.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/presentation/ui/components/helium_elevated_button.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/responsive_helpers.dart';

/// A text button in a signed-out screen's button stack, as wide and tall as the stack's other buttons.
class AuthLinkButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;

  /// [icon] beside [label], before it unless [iconAfterLabel].
  AuthLinkButton({
    super.key,
    required this.onPressed,
    required String label,
    required IconData icon,
    bool iconAfterLabel = false,
  }) : child = _IconLabel(label: label, icon: icon, iconAfterLabel: iconAfterLabel);

  const AuthLinkButton.custom({super.key, required this.onPressed, required this.child});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppConstants.authButtonWidth,
      child: TextButton(style: HeliumElevatedButton.textStyle(context.colorScheme), onPressed: onPressed, child: child),
    );
  }
}

class _IconLabel extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool iconAfterLabel;

  const _IconLabel({required this.label, required this.icon, required this.iconAfterLabel});

  @override
  Widget build(BuildContext context) {
    final iconWidget = Icon(
      icon,
      size: Responsive.getIconSize(context, mobile: 18, tablet: 20, desktop: 22),
      color: context.colorScheme.primary,
    );
    final text = Text(label, style: AppStyles.buttonText(context).copyWith(color: context.colorScheme.primary));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: iconAfterLabel
          ? [text, const SizedBox(width: 8), iconWidget]
          : [iconWidget, const SizedBox(width: 8), text],
    );
  }
}
