import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/config/app_route.dart';
import 'package:heliumapp/config/app_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:logging/logging.dart';
import 'package:timezone/standalone.dart' as tz;

import 'helpers/api_helper.dart';
import 'helpers/test_app.dart';
import 'helpers/test_config.dart';

final _log = Logger('form_save_test');

const _assignmentTitle = 'Lab write-up';
const _editedAssignmentTitle = 'Lab write-up, final';
const _eventTitle = 'Study group';
const _classTitle = 'Marine Biology';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final config = TestConfig();
  initializeTestLogging(environment: config.environment, apiHost: config.projectApiHost);

  group('Form Save Tests', () {
    final apiHelper = ApiHelper();
    bool canProceed = false;

    setUpAll(() async {
      await startSuite('Form Save Tests');
      canProceed = await apiHelper.userExists(config.testEmail);
    });

    tearDownAll(endSuite);

    Future<bool> openAddForm(WidgetTester tester, {required String tab, required String formTitle}) async {
      await initializeTestApp(tester);
      final loggedIn = await loginAndNavigateToPlanner(tester, config.testEmail, config.testPassword);
      expect(loggedIn, isTrue, reason: 'Should be logged in');
      await tester.tap(navigationTab(tab));
      await tester.pumpAndSettle();
      final addShown = await waitForWidget(tester, byName('Add'), timeout: config.apiTimeout);
      expect(addShown, isTrue, reason: '$tab should show its Add button');
      await tester.tap(byName('Add').first);
      await tester.pumpAndSettle();
      return waitForWidget(tester, byName(formTitle), timeout: config.apiTimeout);
    }

    Future<void> saveAndWaitFor(WidgetTester tester, String editTitle) async {
      await tester.tap(byName('Save'));
      await tester.pumpAndSettle();
      final saved = await waitForWidget(tester, byName(RegExp('^$editTitle')), timeout: config.apiTimeout);
      expect(saved, isTrue, reason: 'Saving a new item should keep it open as "$editTitle"');
    }

    namedTestWidgets('1. An assignment added from the Planner saves, edits, and deletes after confirming', (
      tester,
    ) async {
      if (!canProceed) {
        _log.warning('Skipping: user does not exist');
        skipTest('user does not exist (run signup_user_test first)');
        return;
      }

      final opened = await openAddForm(tester, tab: 'Planner', formTitle: 'Add Assignment');
      expect(opened, isTrue, reason: "The Planner's Add should open a new assignment");

      _log.info('Saving a new assignment ...');
      await typeInto(tester, byName('Title'), _assignmentTitle);
      await saveAndWaitFor(tester, 'Edit Assignment');
      final created = await apiHelper.findHomeworkByTitle(_assignmentTitle);
      expect(created, isNotNull, reason: 'The new assignment should be saved');
      await closePageDialog(tester, shellPath: AppRoute.plannerScreen, shellTitle: 'Planner');

      final userZone = tz.getLocation(config.region.timeZone);
      final dueDate = tz.TZDateTime.from(created!.start, userZone);
      router.go(
        '${AppRoute.plannerScreen}?${DeepLinkParam.date}='
        '${dueDate.year}-${dueDate.month.toString().padLeft(2, '0')}-${dueDate.day.toString().padLeft(2, '0')}',
      );
      await tester.pumpAndSettle();
      final courseTitle = (await apiHelper.getCourses())!.firstWhere((c) => c.id == created.course.id).title;

      Future<void> openFromCalendar(String title) async {
        final tile = calendarItemNamed(title, courseTitle: courseTitle);
        final shown = await waitForWidget(tester, tile, timeout: config.apiTimeout);
        expect(shown, isTrue, reason: 'The Planner should show "$title" on its date');
        await tester.tap(await scrollShownCopyIntoView(tester, tile));
        await tester.pumpAndSettle(const Duration(seconds: 3));
        final editorOpened = await waitForWidget(tester, find.text('Edit Assignment'), timeout: config.apiTimeout);
        expect(editorOpened, isTrue, reason: 'Tapping "$title" should open it');
      }

      _log.info('Editing it from the calendar ...');
      await openFromCalendar(_assignmentTitle);
      final titleUpdated = await waitForBrowserTitle(tester, 'Edit Assignment', timeout: const Duration(seconds: 5));
      expect(titleUpdated, isTrue, reason: 'Browser title should update to "Edit Assignment | Helium"');
      await typeInto(tester, byName('Title'), _editedAssignmentTitle);

      await tester.tap(byName(RegExp(r'^Start time\n')));
      await tester.pumpAndSettle();
      final switchToInput = find.byTooltip('Switch to text input mode');
      if (switchToInput.evaluate().isNotEmpty) {
        await tester.tap(switchToInput);
        await tester.pumpAndSettle();
      }
      await typeInto(tester, byName('Hour'), '2');
      await typeInto(tester, byName('Minute'), '00');
      await tester.tap(buttonNamed('PM'));
      await tester.pumpAndSettle();
      await tester.tap(buttonNamed('OK'));
      await tester.pumpAndSettle();

      final completeCheckbox = checkboxNamed('Complete');
      await scrollUntilVisible(tester, completeCheckbox);
      await tester.tap(completeCheckbox);
      await tester.pumpAndSettle();
      final gradeShown = await waitForWidget(tester, byName('Grade'), timeout: const Duration(seconds: 5));
      expect(gradeShown, isTrue, reason: 'Checking Complete should show the Grade field');
      await typeInto(tester, byName('Grade'), '95/100');

      await tester.tap(byName('Save'));
      await tester.pumpAndSettle(const Duration(seconds: 3));
      final editorClosed = await waitForWidgetToDisappear(
        tester,
        find.text('Edit Assignment'),
        timeout: config.apiTimeout,
      );
      expect(editorClosed, isTrue, reason: 'Saving an edit should close the editor');
      expectOnPlannerScreen();

      final edited = await apiHelper.findHomeworkByTitle(_editedAssignmentTitle);
      expect(edited, isNotNull, reason: 'The edited title should be saved');
      final editedStart = tz.TZDateTime.from(edited!.start, userZone);
      expect((editedStart.hour, editedStart.minute), (14, 0), reason: 'The start time should be saved as 2:00 PM');
      expect(edited.completed, isTrue, reason: 'Complete should be saved');
      expect(edited.currentGrade, '95/100', reason: 'The grade should be saved');

      _log.info('Deleting it from its details ...');
      await openFromCalendar(_editedAssignmentTitle);
      await tester.tap(find.byTooltip('Details'));
      await tester.pumpAndSettle();
      await tester.tap(buttonNamed('Delete'));
      await tester.pumpAndSettle();
      final confirmShown = await waitForWidget(tester, byName('Confirm Delete'), timeout: config.apiTimeout);
      expect(confirmShown, isTrue, reason: 'Delete should ask for confirmation');
      await tester.tap(buttonNamed('Delete'));
      await tester.pumpAndSettle();

      final backOnPlanner = await waitForRoute(
        tester,
        AppRoute.plannerScreen,
        browserTitle: 'Planner',
        timeout: config.apiTimeout,
      );
      expect(backOnPlanner, isTrue, reason: 'Deleting should close the editor');
      expect(
        await apiHelper.findHomeworkByTitle(_editedAssignmentTitle),
        isNull,
        reason: 'The assignment should be deleted',
      );
    });

    namedTestWidgets('2. An event added from the Planner saves', (tester) async {
      if (!canProceed) {
        _log.warning('Skipping: user does not exist');
        skipTest('user does not exist (run signup_user_test first)');
        return;
      }

      final opened = await openAddForm(tester, tab: 'Planner', formTitle: 'Add Assignment');
      expect(opened, isTrue, reason: "The Planner's Add should open a new item");
      await tester.tap(find.byTooltip('Event'));
      await tester.pumpAndSettle();
      expect(byName('Add Event'), findsOneWidget, reason: 'Choosing Event should make the new item an event');

      _log.info('Saving a new event ...');
      await typeInto(tester, byName('Title'), _eventTitle);
      await saveAndWaitFor(tester, 'Edit Event');
      final events = await apiHelper.getEvents() ?? [];
      expect(
        events.where((event) => event.title == _eventTitle),
        hasLength(1),
        reason: 'The new event should be saved',
      );

      await closePageDialog(tester, shellPath: AppRoute.plannerScreen, shellTitle: 'Planner');
    });

    namedTestWidgets('3. A class added from Classes saves', (tester) async {
      if (!canProceed) {
        _log.warning('Skipping: user does not exist');
        skipTest('user does not exist (run signup_user_test first)');
        return;
      }

      final opened = await openAddForm(tester, tab: 'Classes', formTitle: 'Add Class');
      expect(opened, isTrue, reason: "Classes' Add should open a new class");

      _log.info('Saving a new class ...');
      await typeInto(tester, byName('Title'), _classTitle);
      await saveAndWaitFor(tester, 'Edit Class');
      final courses = await apiHelper.getCourses() ?? [];
      expect(
        courses.where((course) => course.title == _classTitle),
        hasLength(1),
        reason: 'The new class should be saved',
      );

      await closePageDialog(tester, shellPath: AppRoute.coursesScreen, shellTitle: 'Classes');
    });
  });
}
