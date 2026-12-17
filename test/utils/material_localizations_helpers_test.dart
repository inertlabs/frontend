import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/material_localizations_helpers.dart';

void main() {
  group('HeliumMaterialLocalizationsDelegate', () {
    Future<MaterialLocalizations> load(int firstDayOfWeekIndex) => HeliumMaterialLocalizationsDelegate(
      firstDayOfWeekIndex: firstDayOfWeekIndex,
      dateFormat: 0,
    ).load(const Locale('en'));

    test('overrides the default first day of week for date pickers', () async {
      // WHEN
      final localizations = await load(1);

      // THEN
      expect(localizations, isA<HeliumMaterialLocalizations>());
      expect(localizations.firstDayOfWeekIndex, 1);
    });

    test('keeps Sunday first when the setting is Sunday', () async {
      // WHEN
      final localizations = await load(0);

      // THEN
      expect(localizations.firstDayOfWeekIndex, 0);
    });

    test('reloads when the first day of week changes', () async {
      // GIVEN
      const old = HeliumMaterialLocalizationsDelegate(firstDayOfWeekIndex: 0, dateFormat: 0);
      const updated = HeliumMaterialLocalizationsDelegate(firstDayOfWeekIndex: 6, dateFormat: 0);

      // WHEN
      final reloads = updated.shouldReload(old);
      final localizations = await updated.load(const Locale('en'));

      // THEN
      expect(reloads, isTrue);
      expect(localizations.firstDayOfWeekIndex, 6);
    });
  });

  group('RegionalFormatScope', () {
    Widget buildScope(bool alwaysUse24HourFormat) {
      return MaterialApp(
        builder: (context, child) => RegionalFormatScope(alwaysUse24HourFormat: alwaysUse24HourFormat, child: child!),
        home: Builder(builder: (context) => Text(const TimeOfDay(hour: 15, minute: 0).format(context))),
      );
    }

    testWidgets('formats Material times on a 24-hour clock', (tester) async {
      // GIVEN
      await tester.pumpWidget(buildScope(true));

      // THEN
      expect(find.text('15:00'), findsOneWidget);
    });

    testWidgets('formats Material times on a 12-hour clock', (tester) async {
      // GIVEN
      await tester.pumpWidget(buildScope(false));

      // THEN
      expect(find.text('3:00 PM'), findsOneWidget);
    });
  });

  group('HeliumMaterialLocalizations', () {
    final date = DateTime(2026, 9, 4);
    HeliumMaterialLocalizations forOrder(int dateFormat) => HeliumMaterialLocalizations(
      const DefaultMaterialLocalizations(),
      firstDayOfWeekIndex: 0,
      dateFormat: dateFormat,
    );

    test('month/day/year keeps Material defaults', () {
      final localizations = forOrder(RegionalFormatConstants.dateFormatMonthDayYear);
      expect(localizations.formatMediumDate(date), 'Fri, Sep 4');
      expect(localizations.formatFullDate(date), 'Friday, September 4, 2026');
      expect(localizations.formatCompactDate(date), '09/04/2026');
      expect(localizations.dateHelpText, 'mm/dd/yyyy');
      expect(localizations.parseCompactDate('09/04/2026'), date);
    });

    test('day/month/year reads day-first and parses day-first', () {
      final localizations = forOrder(RegionalFormatConstants.dateFormatDayMonthYear);
      expect(localizations.formatMediumDate(date), 'Fri, 4 Sep');
      expect(localizations.formatShortDate(date), '4 Sep 2026');
      expect(localizations.formatCompactDate(date), '04/09/2026');
      expect(localizations.dateHelpText, 'dd/mm/yyyy');
      expect(localizations.parseCompactDate('04/09/2026'), date);
      expect(localizations.parseCompactDate('31/02/2026'), isNull);
    });
  });
}
