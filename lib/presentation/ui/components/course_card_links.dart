import 'package:flutter/material.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/ui/components/helium_icon_button.dart';
import 'package:heliumapp/utils/print_helpers.dart';
import 'package:heliumapp/utils/url_helpers.dart';

/// The email-teacher and class-website buttons of a class card's title row,
/// each led by its gap.
class CourseCardLinks extends StatelessWidget {
  final String teacherEmail;
  final Uri? website;

  const CourseCardLinks({super.key, required this.teacherEmail, required this.website});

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
              onPressed: () => UrlHelpers.launchMailUrl(teacherEmail),
              icon: Icons.email_outlined,
              label: l10n.plannerEmailTeacherLabel,
              color: context.semanticColors.info,
            ),
          ),
        ],
        if (website case final website?) ...[
          const SizedBox(width: 8),
          PrintHidden(
            child: HeliumIconButton(
              onPressed: () => UrlHelpers.launchWebUrl(website.toString()),
              icon: Icons.launch_outlined,
              label: l10n.plannerLaunchClassWebsiteLabel,
              color: context.semanticColors.success,
            ),
          ),
        ],
      ],
    );
  }
}
