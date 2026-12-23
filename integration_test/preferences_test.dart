import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/utils/date_time_helpers.dart';
import 'package:heliumapp/utils/format_helpers.dart';
import 'package:heliumapp/utils/time_zone_names.dart';
import 'package:integration_test/integration_test.dart';
import 'package:logging/logging.dart';

import 'helpers/api_helper.dart';
import 'helpers/test_app.dart';
import 'helpers/test_config.dart';

final _log = Logger('preferences_test');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final config = TestConfig();
  initializeTestLogging(environment: config.environment, apiHost: config.projectApiHost);

  group('Preferences Tests', () {
    final testEmail = config.testEmail;
    final testPassword = config.testPassword;
    final apiHelper = ApiHelper();

    bool canProceed = false;

    setUpAll(() async {
      await startSuite('Preferences Tests');
      _log.info('Test email: $testEmail');
      canProceed = await apiHelper.userExists(testEmail);
      if (!canProceed) {
        _log.warning('Test user does not exist. Run signup_user_test first.');
      }
    });

    tearDownAll(() async {
      await endSuite();
    });

    namedTestWidgets('1. Preferences shows the regional settings and saves a change', (tester) async {
      if (!canProceed) {
        skipTest('user does not exist (run signup_user_test first)');
        return;
      }

      final settings = await apiHelper.getUserSettings();
      expect(settings, isNotNull, reason: 'Should read settings from the API');

      await initializeTestApp(tester);
      final loggedIn = await loginAndNavigateToPlanner(tester, testEmail, testPassword);
      expect(loggedIn, isTrue, reason: 'Should be logged in');

      _log.info('Opening settings ...');
      final settingsButton = find.byTooltip('Settings');
      final settingsFound = await waitForWidget(tester, settingsButton, timeout: config.apiTimeout);
      expect(settingsFound, isTrue, reason: 'Settings button should be visible');
      await tester.tap(settingsButton);
      await tester.pumpAndSettle(const Duration(seconds: 2));

      _log.info('Navigating to Preferences ...');
      final preferencesItem = find.text('Preferences');
      await scrollUntilVisible(tester, preferencesItem);
      await tester.tap(preferencesItem);
      await tester.pumpAndSettle(const Duration(seconds: 2));

      final timeZoneField = byName('Time zone');
      final loaded = await waitForWidget(tester, timeZoneField, timeout: config.apiTimeout);
      expect(loaded, isTrue, reason: 'Preferences form should load');

      // The regional settings detected at signup populate the form
      expect(
        tester.getSemantics(timeZoneField).value,
        equals(TimeZoneNames.englishLabelFor(settings!['time_zone'] as String)),
        reason: 'Time zone should match the account',
      );
      final now = DateTime.now();
      expect(
        isSelectedOrChecked(tester, byName(HeliumDateTime.dateFormatExample(settings['date_format'] as int, now))),
        isTrue,
        reason: 'Date format should match the account',
      );
      final timeFormat = settings['time_format'] as int;
      expect(
        isSelectedOrChecked(tester, byName(HeliumDateTime.timeFormatExample(timeFormat, now))) ||
            isSelectedOrChecked(
              tester,
              byName(HeliumDateTime.timeFormatExample(timeFormat, now.subtract(const Duration(minutes: 1)))),
            ),
        isTrue,
        reason: 'Time format should match the account (its example is the time the form opened)',
      );
      expect(
        isSelectedOrChecked(tester, byName(HeliumNumber.numberFormatExample(settings['number_format'] as int))),
        isTrue,
        reason: 'Number format should match the account',
      );

      // Toggle a field no other suite depends on and save
      final dragAndDropField = byName('Drag-and-drop on touch devices');
      final originalDragAndDrop = settings['drag_and_drop_on_mobile'] as bool;
      expect(
        isSelectedOrChecked(tester, dragAndDropField),
        equals(originalDragAndDrop),
        reason: 'Drag-and-drop should match the account',
      );
      await scrollUntilVisible(tester, dragAndDropField);
      await tester.tap(dragAndDropField);
      await tester.pumpAndSettle();

      await tester.tap(byName('Save'));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      final saved = await waitForWidgetToDisappear(tester, timeZoneField, timeout: config.apiTimeout);
      expect(saved, isTrue, reason: 'Preferences should close after saving');

      final updated = await apiHelper.getUserSettings();
      expect(
        updated!['drag_and_drop_on_mobile'],
        equals(!originalDragAndDrop),
        reason: 'Saved preference should persist to the account',
      );
      _log.info('Preferences read and save complete');
    });
  });
}
