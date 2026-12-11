import 'package:flutter/material.dart';
import 'package:heliumapp/presentation/ui/components/hover_tap_target.dart';
import 'package:heliumapp/data/models/auth/user_settings_model.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/ui/components/label_delete_action.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/color_helpers.dart';
import 'package:heliumapp/utils/responsive_helpers.dart';

class ResourceTitleLabel extends StatelessWidget {
  final String title;
  final UserSettingsModel userSettings;
  final bool compact;
  final LabelDeleteAction? deleteAction;

  /// Opens the resource's website, from a segment before [deleteAction].
  final VoidCallback? onLaunch;
  final bool fill;
  final TextDecoration? textDecoration;

  const ResourceTitleLabel({
    super.key,
    required this.title,
    required this.userSettings,
    this.compact = false,
    this.deleteAction,
    this.onLaunch,
    this.fill = false,
    this.textDecoration,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: Responsive.getResponsiveValue(context, mobile: 6, desktop: 5)),
            decoration: BoxDecoration(
              color: userSettings.resourceColor,
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(8), bottomLeft: Radius.circular(8)),
            ),
            child: Center(
              child: Icon(
                Icons.book_outlined,
                color: HeliumColors.contrastingTextColor(userSettings.resourceColor),
                size: Responsive.getIconSize(context, mobile: 14, tablet: 16, desktop: 18),
              ),
            ),
          ),
          Flexible(
            fit: fill ? FlexFit.tight : FlexFit.loose,
            child: Container(
              decoration: BoxDecoration(
                color: BadgeColors.background(context, userSettings.resourceColor),
                borderRadius: const BorderRadius.only(topRight: Radius.circular(10), bottomRight: Radius.circular(10)),
                border: Border.all(color: BadgeColors.border(context, userSettings.resourceColor)),
              ),
              child: Row(
                mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    fit: fill ? FlexFit.tight : FlexFit.loose,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 10, vertical: compact ? 2 : 6),
                      child: Text(
                        title,
                        style: (compact ? AppStyles.smallSecondaryText(context) : AppStyles.standardBodyText(context))
                            .copyWith(
                              color: BadgeColors.foreground(context, userSettings.resourceColor),
                              decoration: textDecoration,
                              decorationColor: BadgeColors.foreground(context, userSettings.resourceColor),
                              decorationThickness: textDecoration != null ? 2.0 : null,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (onLaunch case final onLaunch?)
                    ..._buildSegment(
                      context,
                      icon: Icons.launch_outlined,
                      label: AppLocalizations.of(context).resourcesMenuLaunchWebsiteLabel,
                      onPressed: onLaunch,
                    ),
                  if (deleteAction case final deleteAction?)
                    ..._buildSegment(
                      context,
                      icon: Icons.close,
                      label: deleteAction.label,
                      onPressed: deleteAction.onPressed,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildSegment(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return [
      Container(width: 1, color: BadgeColors.border(context, userSettings.resourceColor)),
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Semantics(
            label: label,
            button: true,
            child: Tooltip(
              message: label,
              child: Container(
                constraints: BoxConstraints(minWidth: HoverTapTarget.extentOf(context)),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Center(
                  child: Icon(
                    icon,
                    size: Responsive.getIconSize(context, mobile: 16, tablet: 18, desktop: 20),
                    color: BadgeColors.foreground(context, userSettings.resourceColor),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }
}
