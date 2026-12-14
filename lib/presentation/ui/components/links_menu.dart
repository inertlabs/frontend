import 'package:flutter/material.dart';
import 'package:heliumapp/config/analytics_event.dart';
import 'package:heliumapp/config/app_route.dart';
import 'package:heliumapp/config/app_router.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/data/models/auth/user_settings_model.dart';
import 'package:heliumapp/data/models/planner/resource_model.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/ui/components/helium_icon_button.dart';
import 'package:heliumapp/presentation/ui/components/hover_tap_target.dart';
import 'package:heliumapp/presentation/ui/dialogs/helium_menu.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/deep_link_helpers.dart';
import 'package:heliumapp/utils/url_helpers.dart';

/// What a Links menu holds, in its order: the class website, then the
/// resources.
class LinksMenuItems {
  final Uri? classWebsite;
  final Color? classColor;
  final List<ResourceModel> resources;

  const LinksMenuItems({this.classWebsite, this.classColor, this.resources = const []});

  int get count => (classWebsite == null ? 0 : 1) + resources.length;

  bool get isEmpty => count == 0;

  /// The link opened directly instead of the menu, when it's the only item.
  Uri? get soleLink => count == 1 ? classWebsite ?? resources.first.website : null;
}

/// The launch button for a class's or assignment's links: opens the only link
/// directly, otherwise the Links menu. Shows the item count from two items.
class LinksButton extends StatelessWidget {
  final LinksMenuItems items;
  final OutboundLinkSource? source;

  /// Needed when [items] holds resources, to show them in the menu.
  final UserSettingsModel? userSettings;
  final Color color;

  /// Keeps room for a two-digit count, so buttons beside it line up across rows.
  final bool reservesCountWidth;

  const LinksButton({
    super.key,
    required this.items,
    this.source,
    this.userSettings,
    required this.color,
    this.reservesCountWidth = false,
  });

  /// The width a two-digit count adds to the button.
  static double countExtentOf(BuildContext context) => HeliumIconButton.countExtentOf(context, 88);

  @override
  Widget build(BuildContext context) {
    final button = _buildButton(context);
    if (!reservesCountWidth) return button;

    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: HoverTapTarget.extentOf(context) + countExtentOf(context)),
      child: Align(alignment: AlignmentDirectional.centerStart, child: button),
    );
  }

  Widget _buildButton(BuildContext context) {
    final soleLink = items.soleLink;
    final l10n = AppLocalizations.of(context);
    return Builder(
      builder: (anchorContext) => HeliumIconButton(
        onPressed: () => soleLink == null
            ? showLinksMenu(
                context,
                anchorContext: anchorContext,
                items: items,
                source: source,
                userSettings: userSettings!,
              )
            : UrlHelpers.launchWebUrl(soleLink.toString(), source: source),
        icon: Icons.launch_outlined,
        count: items.count > 1 ? items.count : null,
        label: soleLink == null
            ? l10n.linksShowTooltip
            : items.classWebsite == null
            ? l10n.resourcesMenuLaunchWebsiteLabel
            : l10n.plannerLaunchClassWebsiteLabel,
        color: color,
      ),
    );
  }
}

/// Opens [items] as the Links menu, anchored to [anchorContext] on larger
/// screens or as a bottom sheet on phones. [onLaunched], when set, closes the
/// menu and runs once a link opens.
Future<void> showLinksMenu(
  BuildContext context, {
  required BuildContext anchorContext,
  required LinksMenuItems items,
  OutboundLinkSource? source,
  required UserSettingsModel userSettings,
  VoidCallback? onLaunched,
}) {
  return showHeliumMenu(
    context: context,
    anchorContext: anchorContext,
    builder: (_, _) =>
        _LinksMenuContent(items: items, source: source, userSettings: userSettings, onLaunched: onLaunched),
  );
}

class _LinksMenuContent extends StatelessWidget {
  final LinksMenuItems items;
  final OutboundLinkSource? source;
  final UserSettingsModel userSettings;
  final VoidCallback? onLaunched;

  const _LinksMenuContent({required this.items, this.source, required this.userSettings, this.onLaunched});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final classWebsite = items.classWebsite;
    return HeliumMenuContent(
      width: HeliumMenuContent.listWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          HeliumMenuTitle(title: l10n.linksMenuTitle),
          const SizedBox(height: 8),
          if (classWebsite != null)
            HeliumMenuItemRow(
              icon: Icons.school_outlined,
              iconColor: items.classColor,
              title: l10n.linksMenuClassWebsiteLabel,
              onTap: () => _launch(context, classWebsite),
              action: _buildLaunchButton(context, classWebsite, l10n.plannerLaunchClassWebsiteLabel),
            ),
          for (final resource in items.resources)
            HeliumMenuItemRow(
              icon: Icons.book_outlined,
              iconColor: userSettings.resourceColor,
              title: resource.title,
              onTap: () => navigateAndClearStack(
                context,
                '${AppRoute.resourcesScreen}/${resource.id}/${resourceDialogSteps.first}',
              ),
              action: resource.website == null
                  ? SizedBox.square(
                      dimension: HoverTapTarget.extentOf(context),
                      child: Icon(
                        Icons.chevron_right,
                        color: context.colorScheme.onSurfaceVariant.withValues(alpha: AppStyles.mutedIconAlpha),
                      ),
                    )
                  : _buildLaunchButton(context, resource.website!, l10n.resourcesMenuLaunchWebsiteLabel),
            ),
        ],
      ),
    );
  }

  Widget _buildLaunchButton(BuildContext context, Uri website, String label) {
    return HeliumIconButton(
      onPressed: () => _launch(context, website),
      icon: Icons.launch_outlined,
      label: label,
      color: context.semanticColors.success,
    );
  }

  void _launch(BuildContext context, Uri website) {
    UrlHelpers.launchWebUrl(website.toString(), source: source);
    final onLaunched = this.onLaunched;
    if (onLaunched == null) return;
    Navigator.pop(context);
    onLaunched();
  }
}
