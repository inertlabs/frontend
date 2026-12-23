// The forms leg of the full suite, on its own test user: adding, editing
// and deleting an assignment, and adding an event and a class.
// account_test.dart, planner_test.dart, external_test.dart and
// notes_test.dart are the other legs; full_test.dart runs every suite in one.

import 'delete_user_test.dart' as delete_user_test;
import 'form_save_test.dart' as form_save_test;
import 'signup_user_test.dart' as signup_user_test;

void main() {
  signup_user_test.main();
  form_save_test.main();
  delete_user_test.main();
}
