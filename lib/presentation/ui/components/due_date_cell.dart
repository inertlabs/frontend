import 'package:flutter/material.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/ui/components/date_stamps.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/date_time_helpers.dart';
import 'package:heliumapp/utils/responsive_helpers.dart';
import 'package:timezone/timezone.dart' as tz;

/// A table's Due cell, laid out as Todos lays it out: the date (no weekday on slim phones) stamped with the repeat
/// icon (not on slim phones) and the reminder bell, and a tooltip naming what the stamps mean.
class DueDateCell extends StatelessWidget {
  final DateTime due;
  final bool allDay;
  final tz.Location timeZone;
  final bool repeats;
  final bool hasReminders;
  final bool isSelectable;

  const DueDateCell({
    super.key,
    required this.due,
    required this.allDay,
    required this.timeZone,
    required this.repeats,
    this.hasReminders = false,
    required this.isSelectable,
  });

  @override
  Widget build(BuildContext context) {
    final isSlimMobile = Responsive.isSlimMobile(context);
    final dateText = HeliumDateTime.formatDueForTodos(
      HeliumDateTime.toLocal(due, timeZone),
      allDay: allDay,
      showWeekday: !isSlimMobile,
    );
    final dateStyle = AppStyles.smallSecondaryText(context);
    final showRepeats = !isSlimMobile && repeats;

    final cell = Container(
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.tableCellInset),
      alignment: Alignment.centerLeft,
      child: DateStamps(
        text: dateText,
        style: dateStyle,
        ellipsize: !isSelectable,
        color: context.colorScheme.primary.withValues(alpha: 0.9),
        repeats: showRepeats,
        hasReminders: hasReminders,
        child: isSelectable
            ? SelectableText(dateText, style: dateStyle, maxLines: 1)
            : Text(dateText, style: dateStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
    final tooltip = DateStamps.tooltipFor(
      AppLocalizations.of(context),
      repeats: showRepeats,
      hasReminders: hasReminders,
    );
    return tooltip == null ? cell : Tooltip(message: tooltip, child: cell);
  }
}
