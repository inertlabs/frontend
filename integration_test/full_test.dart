// Runs all integration test suites in order. signup must come first; the
// deep_link/authed/concurrency/external_calendar/note_editor/logout/redirect/
// form_save suites assume the test user already exists; deep_link runs before
// authed because authed clears the example schedule it links into, and
// concurrency runs after it so its edits can't change what that clear keeps.
// delete_user removes it at the end.

import 'authed_user_test.dart' as authed_user_test;
import 'concurrency_test.dart' as concurrency_test;
import 'deep_link_test.dart' as deep_link_test;
import 'delete_user_test.dart' as delete_user_test;
import 'external_calendar_test.dart' as external_calendar_test;
import 'form_save_test.dart' as form_save_test;
import 'logout_test.dart' as logout_test;
import 'note_editor_test.dart' as note_editor_test;
import 'preferences_test.dart' as preferences_test;
import 'redirect_test.dart' as redirect_test;
import 'signup_user_test.dart' as signup_user_test;

void main() {
  signup_user_test.main();
  external_calendar_test.main();
  deep_link_test.main();
  authed_user_test.main();
  concurrency_test.main();
  note_editor_test.main();
  preferences_test.main();
  logout_test.main();
  redirect_test.main();
  form_save_test.main();
  delete_user_test.main();
}
