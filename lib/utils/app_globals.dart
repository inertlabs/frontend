import 'package:flutter/material.dart';
import 'package:heliumapp/config/app_theme.dart' show seedColor;
import 'package:heliumapp/data/models/dropdown_item_model.dart';
import 'package:heliumapp/utils/date_time_helpers.dart';
import 'package:heliumapp/utils/planner_helper.dart';

class AppConstants {
  static const appName = 'Helium';
  static const legalName = 'Inert Labs, LLC';
  static const nativeChannelName = 'com.heliumedu.heliumapp/native';

  static const assignmentIcon = Icons.assignment_outlined;
  static const eventIcon = Icons.event_outlined;
  static const courseScheduleIcon = Icons.school_outlined;
  static const externalCalendarIcon = Icons.hub_outlined;

  static const recurrenceHorizonYears = 5;

  static const uiAnimationDuration = Duration(milliseconds: 300);
  static const completionToggleDebounce = Duration(milliseconds: 400);
  static const bottomSheetMaxHeightFactor = 0.5;

  static const authContainerSize = 120.0;
  static const authButtonWidth = 250.0;
  static const minHeightForTrailingNav = 620.0;
  static const leftPanelDialogWidth = 500.0;
  static const notificationsDialogWidth = 420.0;
  static const centeredDialogWidth = 550.0;

  static const pageHeaderPadding = EdgeInsets.fromLTRB(12, 6, 12, 2);
  static const dialogHeaderPadding = EdgeInsets.fromLTRB(12, 6, 12, 6);
  static const contentTopInset = 8.0;

  /// Screen edge to bordered containers.
  static const pageEdgeInset = 8.0;

  /// Border to content, inside bordered containers and cards.
  static const containerContentInset = 12.0;

  /// Screen edge to content that isn't in a bordered container, where content
  /// inside a container at [pageEdgeInset] also starts.
  static const unboxedContentInset = pageEdgeInset + containerContentInset;

  /// Screen edge to content on the centered sign-in screens.
  static const centerCardContentInset = 16.0;

  /// Below a centered card's logo, the typical content's height, so loading
  /// doesn't resize the card.
  static const centerCardStateAreaMinHeight = 461.0;

  /// Between sections of a centered-card screen: the logo, divider and content, and a form's groups.
  static const centerCardSectionGap = 25.0;

  /// Border to content where space is tight, like the Planner's header.
  static const denseContainerContentInset = 6.0;

  /// Cell edge to content in every table column, so the first and last
  /// columns' content also sits this far from the table's border.
  static const tableCellInset = 8.0;

  /// Between elements of a form or settings stack, stacked or side by side.
  static const itemGap = 12.0;

  /// Form label to its control.
  static const labelGap = 8.0;

  /// Below the last element of a scrolling page.
  static const pageBottomInset = 12.0;

  /// Pointer-host scrollbar, slimmer than Flutter's default so it covers less
  /// of the content it floats over while scrolling.
  static const scrollbarThickness = 6.0;
  static const scrollbarCrossAxisMargin = 1.0;

  static const textFitMinimumScale = 0.85;
  static const textFitMinimumFontSize = 11.0;

  static const dialogContentPadding = EdgeInsets.fromLTRB(
    unboxedContentInset,
    contentTopInset,
    unboxedContentInset,
    20,
  );
}

class RegionalFormatConstants {
  static const dateFormatMonthDayYear = 0;
  static const dateFormatDayMonthYear = 1;

  static const timeFormatTwelveHour = 0;
  static const timeFormatTwentyFourHour = 1;

  static const numberFormatPoint = 0;
  static const numberFormatComma = 1;

  static const weekStartsOnSunday = 0;

  static const usLetterPaperRegions = {
    'BZ',
    'CA',
    'CL',
    'CO',
    'CR',
    'GT',
    'MX',
    'NI',
    'PA',
    'PH',
    'PR',
    'SV',
    'US',
    'VE',
  };

  static const dateFormats = [dateFormatMonthDayYear, dateFormatDayMonthYear];
  static const timeFormats = [timeFormatTwelveHour, timeFormatTwentyFourHour];
  static const numberFormats = [numberFormatPoint, numberFormatComma];
}

class FallbackConstants {
  static const fallbackColor = seedColor;
}

/// Colors for planner item types (Homework, Class Schedules, External Calendars); events
/// use the user's events color.
class PlannerTypeColors {
  static const homework = Color(0xffcfa25e);
  static const classSchedules = Color(0xff5658d7);
  static const externalCalendars = Color(0xff049f71);
  static const _rainbowGradient = LinearGradient(
    colors: [Color(0xffec6f92), Color(0xffdc7d50), Color(0xff049f71), Color(0xff5658d7), Color(0xffc964b5)],
  );
  static Widget rainbowIcon(IconData icon, {double size = 18}) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => _rainbowGradient.createShader(bounds),
      child: Icon(icon, size: size),
    );
  }
}

class CalendarConstants {
  static const List<String> dayNames = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
  static const List<String> defaultViews = ['Month', 'Week', 'Day', 'Todos', 'Agenda', '3-Day'];

  static List<DropdownItemModel<String>> get dayNamesItems => [
    for (final (index, dayName) in dayNames.indexed)
      DropdownItemModel(id: index, value: dayName, label: HeliumDateTime.weekdayNames[index]),
  ];

  static List<DropdownItemModel<String>> get defaultViewItems => PlannerView.values.map((view) {
    final apiIndex = PlannerHelper.mapHeliumViewToApiView(view);
    return DropdownItemModel(id: apiIndex, value: defaultViews[apiIndex], label: view.label);
  }).toList();
}
