// The account leg of the full suite, on its own test user: signup, the
// account's own settings, signing out and back in, and account deletion.
// planner_test.dart, external_test.dart, notes_test.dart and forms_test.dart
// are the other legs; full_test.dart runs every suite in one.

import 'delete_user_test.dart' as delete_user_test;
import 'logout_test.dart' as logout_test;
import 'preferences_test.dart' as preferences_test;
import 'redirect_test.dart' as redirect_test;
import 'signup_user_test.dart' as signup_user_test;

void main() {
  signup_user_test.main();
  preferences_test.main();
  logout_test.main();
  redirect_test.main();
  delete_user_test.main();
}
