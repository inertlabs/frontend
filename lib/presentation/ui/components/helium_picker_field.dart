import 'package:flutter/material.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/ui/components/helium_text.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/date_time_helpers.dart';
import 'package:heliumapp/utils/responsive_helpers.dart';

/// A tappable field showing the selected date with a trailing calendar icon.
/// [onTap] owns the `showHeliumDatePicker` call, so each caller keeps its own bounds.
class HeliumDateField extends StatelessWidget {
  final String? label;
  final DateTime? date;
  final VoidCallback onTap;
  final Color? backgroundColor;

  const HeliumDateField({super.key, required this.onTap, this.label, this.date, this.backgroundColor});

  @override
  Widget build(BuildContext context) {
    return _PickerFieldBox(
      label: label,
      valueText: date != null ? HeliumDateTime.formatDate(date!) : '',
      icon: Icons.calendar_today_outlined,
      backgroundColor: backgroundColor,
      onTap: onTap,
    );
  }
}

/// A start date, with an optional end date and optional start and end times.
/// Side by side (dates in one row, times in the next) on wider screens; stacked
/// as start date, start time, end date, end time on narrow phones.
class HeliumDateRangeFields extends StatelessWidget {
  final DateTime? from;
  final DateTime? to;
  final VoidCallback onFromTap;
  final VoidCallback? onToTap;
  final bool showsEnd;
  final TimeOfDay? fromTime;
  final VoidCallback? onFromTimeTap;
  final TimeOfDay? toTime;
  final VoidCallback? onToTimeTap;
  final String? fromLabel;
  final String? toLabel;
  final String? fromTimeLabel;
  final String? toTimeLabel;
  final Color? backgroundColor;

  const HeliumDateRangeFields({
    super.key,
    required this.from,
    this.to,
    required this.onFromTap,
    this.onToTap,
    this.showsEnd = true,
    this.fromTime,
    this.onFromTimeTap,
    this.toTime,
    this.onToTimeTap,
    this.fromLabel,
    this.toLabel,
    this.fromTimeLabel,
    this.toTimeLabel,
    this.backgroundColor,
  }) : assert(!showsEnd || onToTap != null),
       assert(onFromTimeTap == null || !showsEnd || onToTimeTap != null);

  bool get _showsTimes => onFromTimeTap != null;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fromField = HeliumDateField(
      label: fromLabel ?? l10n.pickerFromLabel,
      date: from,
      backgroundColor: backgroundColor,
      onTap: onFromTap,
    );
    final toField = showsEnd
        ? HeliumDateField(
            label: toLabel ?? l10n.pickerToLabel,
            date: to,
            backgroundColor: backgroundColor,
            onTap: onToTap!,
          )
        : null;
    final fromTimeField = _showsTimes
        ? HeliumTimeField(label: fromTimeLabel, time: fromTime, backgroundColor: backgroundColor, onTap: onFromTimeTap!)
        : null;
    final toTimeField = _showsTimes && showsEnd
        ? HeliumTimeField(label: toTimeLabel, time: toTime, backgroundColor: backgroundColor, onTap: onToTimeTap!)
        : null;

    if (showsEnd && Responsive.isNarrowMobile(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _withGaps([fromField, ?fromTimeField, toField!, ?toTimeField]),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _withGaps([
        _row([fromField, ?toField]),
        if (fromTimeField != null) _row([fromTimeField, ?toTimeField]),
      ]),
    );
  }

  Widget _row(List<Widget> fields) {
    if (fields.length == 1) return fields.single;
    return Row(
      children: [
        Expanded(child: fields.first),
        const SizedBox(width: AppConstants.itemGap),
        Expanded(child: fields.last),
      ],
    );
  }

  List<Widget> _withGaps(List<Widget> children) => [
    for (final (index, child) in children.indexed) ...[
      if (index > 0) const SizedBox(height: AppConstants.itemGap),
      child,
    ],
  ];
}

/// A tappable field showing the selected time with a trailing clock icon.
/// [onTap] owns the `showTimePicker` call, so each caller keeps its own bounds.
class HeliumTimeField extends StatelessWidget {
  final String? label;
  final TimeOfDay? time;
  final VoidCallback onTap;
  final Color? backgroundColor;

  const HeliumTimeField({super.key, required this.onTap, this.label, this.time, this.backgroundColor});

  @override
  Widget build(BuildContext context) {
    return _PickerFieldBox(
      label: label,
      valueText: time != null ? HeliumTime.format(time!) : '',
      icon: Icons.access_time,
      backgroundColor: backgroundColor,
      onTap: onTap,
    );
  }
}

class _PickerFieldBox extends StatelessWidget {
  final String? label;
  final String valueText;
  final IconData icon;
  final Color? backgroundColor;
  final VoidCallback onTap;

  const _PickerFieldBox({
    required this.label,
    required this.valueText,
    required this.icon,
    required this.backgroundColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final field = Semantics(
      label: label,
      button: true,
      child: GestureDetector(
        onTap: () {
          Feedback.forTap(context);
          onTap();
        },
        child: InputDecorator(
          textAlignVertical: TextAlignVertical.center,
          decoration: AppStyles.formFieldDecoration(context).copyWith(fillColor: backgroundColor),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: HeliumText(valueText, style: AppStyles.formText(context))),
              Icon(
                icon,
                color: context.colorScheme.primary,
                size: Responsive.getIconSize(context, mobile: 18, tablet: 20, desktop: 22),
              ),
            ],
          ),
        ),
      ),
    );

    if (label == null) return field;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Text(label!, style: AppStyles.formLabel(context))),
        const SizedBox(height: AppConstants.labelGap),
        field,
      ],
    );
  }
}
