import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/config/app_route.dart';
import 'package:heliumapp/config/app_router.dart';
import 'package:heliumapp/data/models/planner/request/homework_request_model.dart';
import 'package:heliumapp/data/models/planner/request/note_request_model.dart';
import 'package:integration_test/integration_test.dart';
import 'package:logging/logging.dart';

import 'helpers/api_helper.dart';
import 'helpers/test_app.dart';
import 'helpers/test_config.dart';

final _log = Logger('concurrency_test');

const _conflictTitle = 'Changed on Another Device';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final config = TestConfig();
  initializeTestLogging(environment: config.environment, apiHost: config.projectApiHost);

  group('Concurrency Tests', () {
    final apiHelper = ApiHelper();
    bool canProceed = false;

    setUpAll(() async {
      await startSuite('Concurrency Tests');
      canProceed = await apiHelper.userExists(config.testEmail);
    });

    tearDownAll(() async {
      await endSuite();
    });

    Future<bool> login(WidgetTester tester) async {
      if (!canProceed) {
        _log.warning('Skipping: user does not exist');
        skipTest('user does not exist (run signup_user_test first)');
        return false;
      }
      await initializeTestApp(tester);
      final loggedIn = await loginAndNavigateToPlanner(tester, config.testEmail, config.testPassword);
      expect(loggedIn, isTrue, reason: 'Should be logged in');
      return true;
    }

    namedTestWidgets('1. Saving an assignment changed on another device prompts, and both choices resolve it', (
      tester,
    ) async {
      if (!await login(tester)) return;

      final homework = await apiHelper.findHomeworkByTitle('Quiz 4');
      expect(homework, isNotNull, reason: 'A kept Quiz 4 should exist');
      final originalTitle = homework!.title;

      Future<void> changeElsewhere(int priority) async {
        final changed = await apiHelper.updateHomework(
          groupId: homework.courseGroup,
          courseId: homework.course.id,
          homeworkId: homework.id,
          request: HomeworkRequestModel(priority: priority),
        );
        expect(changed, isTrue, reason: 'The other device\'s change should save');
      }

      Future<void> openEditor() async {
        router.go('${AppRoute.plannerScreen}/$plannerItemHomeworkPath/${homework.id}/${plannerItemDialogSteps.first}');
        final opened = await waitForWidget(tester, byName('Title'), timeout: config.apiTimeout);
        expect(opened, isTrue, reason: 'The assignment editor should open');
      }

      Future<void> saveWithTitle(String title) async {
        await enterTextInField(tester, byName('Title'), title);
        await tester.tap(byName('Save'));
        await tester.pumpAndSettle();
        final prompted = await waitForWidget(tester, find.text(_conflictTitle), timeout: config.apiTimeout);
        expect(prompted, isTrue, reason: 'A stale save should ask how to resolve it');
      }

      _log.info('Discard Changes discards this device\'s edit ...');
      await openEditor();
      await changeElsewhere(10);
      await saveWithTitle('$originalTitle (stale)');
      await tester.tap(buttonNamed('Discard Changes'));
      await tester.pumpAndSettle();
      final reloaded = await waitForWidget(tester, byValue(originalTitle), timeout: config.apiTimeout);
      expect(reloaded, isTrue, reason: 'Discard Changes should refill the form with the saved title');

      _log.info('Save Changes saves this device\'s edit ...');
      await changeElsewhere(90);
      await saveWithTitle('$originalTitle (mine)');
      await tester.tap(buttonNamed('Save Changes'));
      await tester.pumpAndSettle();
      final closed = await waitForWidgetToDisappear(tester, byName('Edit Assignment'), timeout: config.apiTimeout);
      expect(closed, isTrue, reason: 'The editor should close after saving');
      final saved = await apiHelper.findHomeworkByTitle('$originalTitle (mine)');
      expect(saved, isNotNull, reason: 'Save Changes should save this device\'s title');

      await apiHelper.updateHomework(
        groupId: homework.courseGroup,
        courseId: homework.course.id,
        homeworkId: homework.id,
        request: HomeworkRequestModel(title: originalTitle),
      );
    });

    namedTestWidgets('2. A note changed on another device discards this device\'s changes on Discard Changes', (
      tester,
    ) async {
      if (!await login(tester)) return;

      final note = await apiHelper.createNote(
        NoteRequestModel(
          title: 'Concurrency Note',
          content: {
            'ops': [
              {'insert': 'Original\n'},
            ],
          },
        ),
      );
      expect(note, isNotNull, reason: 'The note should be created');

      router.go('${AppRoute.notebookScreen}/${note!.id}');
      final titleField = byValue('Concurrency Note');
      final opened = await waitForWidget(tester, titleField, timeout: config.apiTimeout);
      expect(opened, isTrue, reason: 'The note editor should open');

      // The other device saves first, then this one edits right away: well
      // inside the 30s auto-pull interval, so the editor still holds the
      // version it opened with when its autosave runs.
      _log.info('Another device saves, then this one edits ...');
      final changed = await apiHelper.updateNote(note.id, NoteRequestModel(title: 'Concurrency Note (theirs)'));
      expect(changed, isTrue, reason: 'The other device\'s change should save');
      await enterTextInField(tester, titleField, 'Concurrency Note (mine)');

      final prompted = await waitForWidget(tester, find.text(_conflictTitle), timeout: config.apiTimeout);
      expect(prompted, isTrue, reason: 'The stale autosave should prompt');
      await tester.pumpAndSettle();

      await tester.tap(buttonNamed('Discard Changes'));
      await tester.pumpAndSettle();
      final loaded = await waitForWidget(tester, byValue('Concurrency Note (theirs)'), timeout: config.apiTimeout);
      expect(loaded, isTrue, reason: 'The editor should show the other version');

      final notes = (await apiHelper.getNotes())!;
      expect(
        notes.where((n) => n.title.startsWith('Concurrency Note (mine)')),
        isEmpty,
        reason: 'Discard Changes should not keep this device\'s text anywhere',
      );

      await closePageDialog(tester, shellPath: AppRoute.notebookScreen, shellTitle: 'Notebook');
      await apiHelper.deleteNote(note.id);
    });
  });
}
