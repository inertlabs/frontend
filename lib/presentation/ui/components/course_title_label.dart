import 'package:flutter/material.dart';
import 'package:heliumapp/presentation/ui/components/hover_tap_target.dart';
import 'package:heliumapp/presentation/ui/components/label_delete_action.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/color_helpers.dart';
import 'package:heliumapp/utils/responsive_helpers.dart';

class CourseTitleLabel extends StatelessWidget {
  final String title;
  final Color color;
  final bool showIcon;
  final bool compact;
  final IconData? icon;
  final LabelDeleteAction? deleteAction;
  final bool fill;

  const CourseTitleLabel({
    super.key,
    required this.title,
    required this.color,
    this.showIcon = true,
    this.compact = false,
    this.icon,
    this.deleteAction,
    this.fill = false,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showIcon)
            Container(
              padding: EdgeInsets.symmetric(horizontal: Responsive.getResponsiveValue(context, mobile: 6, desktop: 5)),
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.only(topLeft: Radius.circular(20), bottomLeft: Radius.circular(20)),
              ),
              child: Center(
                child: Icon(
                  icon ?? Icons.school_outlined,
                  color: HeliumColors.contrastingTextColor(color),
                  size: Responsive.getIconSize(context, mobile: 14, tablet: 16, desktop: 18),
                ),
              ),
            ),
          Flexible(
            fit: fill ? FlexFit.tight : FlexFit.loose,
            child: Container(
              decoration: BoxDecoration(
                color: BadgeColors.background(context, color),
                borderRadius: showIcon
                    ? const BorderRadius.only(topRight: Radius.circular(20), bottomRight: Radius.circular(20))
                    : BorderRadius.circular(20),
                border: Border.all(color: BadgeColors.border(context, color)),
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
                            .copyWith(color: BadgeColors.foreground(context, color)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (deleteAction case final deleteAction?) ...[
                    Container(width: 1, color: BadgeColors.border(context, color)),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: deleteAction.onPressed,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: Semantics(
                          label: deleteAction.label,
                          button: true,
                          child: Tooltip(
                            message: deleteAction.label,
                            child: Container(
                              constraints: BoxConstraints(minWidth: HoverTapTarget.extentOf(context)),
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Center(
                                child: Icon(
                                  Icons.close,
                                  size: Responsive.getIconSize(context, mobile: 16, tablet: 18, desktop: 20),
                                  color: BadgeColors.foreground(context, color),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
