import 'package:flutter/material.dart';
import 'package:heliumapp/config/analytics_event.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/data/models/auth/user_settings_model.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/ui/components/helium_icon_button.dart';
import 'package:heliumapp/presentation/ui/components/links_menu.dart';
import 'package:heliumapp/utils/print_helpers.dart';
import 'package:heliumapp/utils/url_helpers.dart';

/// The email-teacher and links buttons of a class card's title row, each led
/// by its gap.
class CourseCardLinks extends StatelessWidget {
  final String teacherEmail;
  final LinksMenuItems links;
  final OutboundLinkSource? emailSource;
  final OutboundLinkSource? linksSource;

  /// Needed when [links] holds resources, to show them in the Links menu.
  final UserSettingsModel? userSettings;

  const CourseCardLinks({
    super.key,
    required this.teacherEmail,
    required this.links,
    this.emailSource,
    this.linksSource,
    this.userSettings,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (teacherEmail.isNotEmpty) ...[
          const SizedBox(width: 8),
          PrintHidden(
            child: HeliumIconButton(
              onPressed: () => UrlHelpers.launchMailUrl(teacherEmail, source: emailSource),
              icon: Icons.email_outlined,
              label: l10n.plannerEmailTeacherLabel,
              color: context.semanticColors.info,
            ),
          ),
        ],
        if (!links.isEmpty) ...[
          const SizedBox(width: 8),
          PrintHidden(
            child: LinksButton(
              items: links,
              source: linksSource,
              userSettings: userSettings,
              color: context.semanticColors.success,
            ),
          ),
        ],
      ],
    );
  }
}
