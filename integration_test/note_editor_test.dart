import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/config/app_route.dart';
import 'package:integration_test/integration_test.dart';
import 'package:logging/logging.dart';

import 'helpers/api_helper.dart';
import 'helpers/test_app.dart';
import 'helpers/test_config.dart';

final _log = Logger('note_editor_test');

const _noteTitle = 'Lab Notes';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final config = TestConfig();
  initializeTestLogging(environment: config.environment, apiHost: config.projectApiHost);

  group('Note Editor Tests', () {
    final apiHelper = ApiHelper();
    bool canProceed = false;

    Future<void> deleteTestNotes() async {
      for (final note in (await apiHelper.getNotes()) ?? []) {
        if (note.title == _noteTitle) await apiHelper.deleteNote(note.id);
      }
    }

    setUpAll(() async {
      await startSuite('Note Editor Tests');
      canProceed = await apiHelper.userExists(config.testEmail);
      if (canProceed) await deleteTestNotes();
    });

    tearDownAll(() async {
      if (canProceed) await deleteTestNotes();
      await endSuite();
    });

    namedTestWidgets('1. A new note autosaves what is typed and reopens from the Notebook', (tester) async {
      if (!canProceed) {
        _log.warning('Skipping: user does not exist');
        skipTest('user does not exist (run signup_user_test first)');
        return;
      }

      await initializeTestApp(tester);
      final loggedIn = await loginAndNavigateToPlanner(tester, config.testEmail, config.testPassword);
      expect(loggedIn, isTrue, reason: 'Should be logged in');

      _log.info('Opening a new note ...');
      await tester.tap(navigationTab('Notebook'));
      await tester.pumpAndSettle();
      final notebookShown = await waitForWidget(tester, byName('Add'), timeout: config.apiTimeout);
      expect(notebookShown, isTrue, reason: 'Notebook should show its Add button');
      await tester.tap(byName('Add').first);
      await tester.pumpAndSettle();
      final editorOpened = await waitForWidget(tester, byName('Add Note'), timeout: config.apiTimeout);
      expect(editorOpened, isTrue, reason: 'The new note editor should open');

      _log.info('Typing the title ...');
      await typeInto(tester, byName('Title'), _noteTitle);

      _log.info('Waiting for autosave ...');
      final autosaved = await waitForWidget(tester, find.byTooltip('Auto-save active'), timeout: config.apiTimeout);
      expect(autosaved, isTrue, reason: 'Autosave should create the note without a Save tap');
      final saved = ((await apiHelper.getNotes()) ?? []).where((note) => note.title == _noteTitle);
      expect(saved, hasLength(1), reason: 'Autosave should save the typed title once');

      _log.info('Closing and reopening the note ...');
      await tester.tap(byName('Close'));
      await tester.pumpAndSettle();
      await typeInto(tester, byName('Search ...'), _noteTitle);
      await tester.pumpAndSettle(const Duration(seconds: 1));
      final listed = await waitForWidget(tester, byValue(_noteTitle), timeout: config.apiTimeout);
      expect(listed, isTrue, reason: 'The saved note should be listed in the Notebook');
      await tester.tap(byName('Edit'));
      await tester.pumpAndSettle();
      final reopened = await waitForWidget(tester, byName('Edit Note'), timeout: config.apiTimeout);
      expect(reopened, isTrue, reason: 'The note should reopen in its editor');
      expect(byValue(_noteTitle), findsOneWidget, reason: 'The reopened note should show its saved title');

      await closePageDialog(tester, shellPath: AppRoute.notebookScreen, shellTitle: 'Notebook');
    });
  });
}
