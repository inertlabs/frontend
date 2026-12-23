// The planner leg of the full suite, on its own test user: signup creates it,
// the planner suite runs, delete_user removes it. account_test.dart,
// external_test.dart, notes_test.dart and forms_test.dart are the other legs;
// full_test.dart runs every suite in one.

import 'authed_user_test.dart' as authed_user_test;
import 'delete_user_test.dart' as delete_user_test;
import 'signup_user_test.dart' as signup_user_test;

void main() {
  signup_user_test.main();
  authed_user_test.main();
  delete_user_test.main();
}
