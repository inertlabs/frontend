import 'package:flutter/material.dart';
import 'package:heliumapp/config/analytics_event.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/data/models/auth/user_settings_model.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/features/planner/dialogs/planner_item_action_dialog.dart';
import 'package:heliumapp/presentation/ui/components/links_menu.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/date_time_helpers.dart';
import 'package:heliumapp/utils/url_helpers.dart';

/// Options presented when a user taps a course schedule event on the planner
class CourseScheduleEventActions {
  /// Called when the user skips every meeting the class has that day. Receives
  /// the occurrence date.
  final Future<void> Function(DateTime date)? onSkip;

  final Future<void> Function(DateTime date)? onSkipMeeting;

  /// The class's links, shown as an option when there are any.
  final LinksMenuItems links;

  final UserSettingsModel userSettings;

  /// Called when the user taps "Edit class schedule"
  final VoidCallback onEditSchedule;

  const CourseScheduleEventActions({
    this.onSkip,
    this.onSkipMeeting,
    required this.links,
    required this.userSettings,
    required this.onEditSchedule,
  });
}

/// Shows an adaptive action menu for a course schedule event.
void showCourseScheduleEventDialog({
  required BuildContext context,
  required String courseTitle,
  required Color courseColor,
  required DateTime occurrenceDate,
  required String whenLabel,
  required CourseScheduleEventActions actions,
}) {
  final meetsMoreThanOnce = actions.onSkipMeeting != null;
  showPlannerItemActionDialog(
    context: context,
    icon: AppConstants.courseScheduleIcon,
    title: courseTitle,
    color: courseColor,
    whenLabel: whenLabel,
    actions: [
      if (meetsMoreThanOnce)
        PlannerItemAction(
          icon: Icons.block_outlined,
          label: AppLocalizations.of(context).courseScheduleSkipMeetingAction,
          iconColor: context.colorScheme.error,
          onTap: () => actions.onSkipMeeting!(occurrenceDate),
        ),
      if (actions.onSkip != null)
        PlannerItemAction(
          icon: meetsMoreThanOnce ? Icons.event_busy_outlined : Icons.block_outlined,
          label: meetsMoreThanOnce
              ? AppLocalizations.of(context).courseScheduleSkipDayAction(
                  HeliumDateTime.formatDate(occurrenceDate, showYear: false, inSentence: true),
                )
              : AppLocalizations.of(context).courseScheduleSkipClassAction,
          iconColor: context.colorScheme.error,
          onTap: () => actions.onSkip!(occurrenceDate),
        ),
      PlannerItemAction(
        icon: Icons.edit_outlined,
        label: AppLocalizations.of(context).courseScheduleEditAction,
        onTap: actions.onEditSchedule,
      ),
      if (actions.links.soleLink case final soleLink?)
        PlannerItemAction(
          icon: Icons.launch_outlined,
          label: actions.links.classWebsite == null
              ? AppLocalizations.of(context).courseScheduleOpenResourceWebsiteAction
              : AppLocalizations.of(context).courseScheduleOpenWebsiteAction,
          iconColor: context.semanticColors.success,
          onTap: () => UrlHelpers.launchWebUrl(soleLink.toString(), source: OutboundLinkSource.classTimeDialogLinks),
        )
      else if (!actions.links.isEmpty)
        PlannerItemAction.anchored(
          icon: Icons.launch_outlined,
          label: AppLocalizations.of(context).courseScheduleOpenLinksAction,
          iconColor: context.semanticColors.success,
          onAnchoredTap: (anchorContext, closeDialog) => showLinksMenu(
            context,
            anchorContext: anchorContext,
            items: actions.links,
            source: OutboundLinkSource.classTimeDialogLinks,
            userSettings: actions.userSettings,
            onLaunched: closeDialog,
          ),
        ),
    ],
  );
}
