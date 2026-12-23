// The external leg of the full suite, on its own test user: what reaches the
// planner from outside this session (calendar feeds, links, edits on another
// device). account_test.dart, planner_test.dart, notes_test.dart and
// forms_test.dart are the other legs; full_test.dart runs every suite in one.

import 'concurrency_test.dart' as concurrency_test;
import 'deep_link_test.dart' as deep_link_test;
import 'delete_user_test.dart' as delete_user_test;
import 'external_calendar_test.dart' as external_calendar_test;
import 'signup_user_test.dart' as signup_user_test;

void main() {
  signup_user_test.main();
  external_calendar_test.main();
  deep_link_test.main();
  concurrency_test.main();
  delete_user_test.main();
}
